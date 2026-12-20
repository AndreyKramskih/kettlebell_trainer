import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

class HeartRateService extends ChangeNotifier {
  static final Guid heartRateServiceUuid = Guid(
    '0000180d-0000-1000-8000-00805f9b34fb',
  );
  static final Guid heartRateMeasurementUuid = Guid(
    '00002a37-0000-1000-8000-00805f9b34fb',
  );

  static final Guid batteryServiceUuid = Guid(
    '0000180f-0000-1000-8000-00805f9b34fb',
  );
  static final Guid batteryLevelUuid = Guid(
    '00002a19-0000-1000-8000-00805f9b34fb',
  );

  BluetoothDevice? _device;
  BluetoothCharacteristic? _heartRateCharacteristic;
  StreamSubscription<List<int>>? _hrSubscription;
  StreamSubscription<List<ScanResult>>? _scanSubscription;
  StreamSubscription<BluetoothConnectionState>? _connectionSubscription;

  int _currentHeartRate = 0;
  int? _batteryLevel;
  bool _isScanning = false;
  bool _isConnected = false;
  String? _errorMessage;
  String _statusMessage = 'Готов к поиску';

  // --- Для переподключения ---
  bool _isReconnecting = false;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 5;
  Timer? _reconnectTimer;
  BluetoothDevice? _lastConnectedDevice;
  bool _manualDisconnect = false;

  // Геттеры
  int get currentHeartRate => _currentHeartRate;
  int? get batteryLevel => _batteryLevel;
  bool get isScanning => _isScanning;
  bool get isConnected => _isConnected;
  bool get isReconnecting => _isReconnecting;
  String? get errorMessage => _errorMessage;
  String get statusMessage => _statusMessage;
  BluetoothDevice? get device => _device;

  /// ============================================================
  /// Сканирование
  /// ============================================================
  Future<void> startScan() async {
    _errorMessage = null;
    _statusMessage = 'Запускаем сканирование...';
    _isScanning = true;
    _manualDisconnect = false;
    notifyListeners();

    try {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
      ].request();

      if (statuses[Permission.bluetoothScan] != PermissionStatus.granted ||
          statuses[Permission.bluetoothConnect] != PermissionStatus.granted) {
        _errorMessage = 'Нужны разрешения на Bluetooth';
        _statusMessage = 'Нет разрешений';
        _isScanning = false;
        notifyListeners();
        return;
      }

      final currentState = await FlutterBluePlus.adapterState.first;
      if (currentState != BluetoothAdapterState.on) {
        _errorMessage = 'Включите Bluetooth в настройках телефона';
        _statusMessage = 'Bluetooth выключен';
        _isScanning = false;
        notifyListeners();
        return;
      }

      await _scanSubscription?.cancel();
      if (FlutterBluePlus.isScanningNow) {
        await FlutterBluePlus.stopScan();
      }

      _scanSubscription = FlutterBluePlus.onScanResults.listen((results) {
        for (final r in results) {
          final advName = r.advertisementData.advName;
          final platName = r.device.platformName;
          final upperName = '$advName $platName'.toUpperCase();
          final hasHrService = r.advertisementData.serviceUuids.any(
            (u) => u.toString().toLowerCase().contains('180d'),
          );

          if (upperName.contains('H6M') ||
              upperName.contains('COOSPO') ||
              upperName.contains('HW706') ||
              upperName.contains('POLAR') ||
              hasHrService) {
            FlutterBluePlus.stopScan();
            _isScanning = false;
            _statusMessage = 'Найден, подключаемся...';
            notifyListeners();
            connectToDevice(r.device);
            return;
          }
        }
      });

      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 15));

      Future.delayed(const Duration(seconds: 16), () {
        if (_isScanning && !_isConnected) {
          _isScanning = false;
          _errorMessage =
              'Устройства не найдены за 15 секунд. Проверьте, что пульсометр надет.';
          _statusMessage = 'Не найдено';
          notifyListeners();
        }
      });
    } catch (e) {
      print('BLE Ошибка: $e');
      _errorMessage = 'Ошибка: $e';
      _isScanning = false;
      notifyListeners();
    }
  }

  /// ============================================================
  /// Подключение
  /// ============================================================
  Future<void> connectToDevice(BluetoothDevice device) async {
    try {
      _device = device;
      _lastConnectedDevice = device;
      _manualDisconnect = false;
      _statusMessage = 'Подключаемся к ${device.platformName}...';
      notifyListeners();

      await device.connect(
        autoConnect: false,
        timeout: const Duration(seconds: 15),
      );
      _isConnected = true;
      _statusMessage = 'Подключено. Ищем сервис Heart Rate...';
      notifyListeners();

      await _connectionSubscription?.cancel();
      _connectionSubscription = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected && _isConnected) {
          _isConnected = false;
          _currentHeartRate = 0;
          _batteryLevel = null;
          _statusMessage = 'Соединение потеряно';
          notifyListeners();

          // Автоматическое переподключение, если не ручное отключение
          if (!_manualDisconnect && !_isReconnecting) {
            _startReconnect();
          }
        }
      });

      final services = await device.discoverServices();
      for (final service in services) {
        if (service.uuid == heartRateServiceUuid) {
          for (final characteristic in service.characteristics) {
            if (characteristic.uuid == heartRateMeasurementUuid) {
              _heartRateCharacteristic = characteristic;
              break;
            }
          }
        }
      }

      if (_heartRateCharacteristic == null) {
        _errorMessage = 'Не найдена характеристика Heart Rate.';
        _statusMessage = 'Сервис не найден';
        await device.disconnect();
        _isConnected = false;
        notifyListeners();
        return;
      }

      await _heartRateCharacteristic!.setNotifyValue(true);
      _hrSubscription = _heartRateCharacteristic!.onValueReceived.listen((
        value,
      ) {
        _parseHeartRate(value);
      });

      // Читаем батарею
      await _readBattery(services);

      _statusMessage = 'Получаем пульс...';
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Ошибка подключения: $e';
      _statusMessage = 'Ошибка';
      _isConnected = false;
      notifyListeners();
    }
  }

  /// ============================================================
  /// Парсинг пульса
  /// ============================================================
  void _parseHeartRate(List<int> data) {
    if (data.length < 2) return;
    final flags = data[0];
    int hr;
    if ((flags & 0x01) == 0) {
      hr = data[1];
    } else {
      if (data.length < 3) return;
      hr = data[1] | (data[2] << 8);
    }
    _currentHeartRate = hr;
    notifyListeners();
  }

  /// ============================================================
  /// Чтение батареи
  /// ============================================================
  Future<void> _readBattery(List<BluetoothService> services) async {
    for (final service in services) {
      if (service.uuid == batteryServiceUuid) {
        for (final characteristic in service.characteristics) {
          if (characteristic.uuid == batteryLevelUuid) {
            try {
              final value = await characteristic.read();
              if (value.isNotEmpty) {
                _batteryLevel = value[0];
                debugPrint('Уровень заряда: $_batteryLevel%');
              }
            } catch (e) {
              debugPrint('Не удалось прочитать батарею: $e');
            }
            break;
          }
        }
      }
    }
  }

  /// ============================================================
  /// Автоматическое переподключение
  /// ============================================================
  void _startReconnect() {
    if (_isReconnecting || _lastConnectedDevice == null) return;
    _isReconnecting = true;
    _reconnectAttempts = 0;
    _statusMessage = 'Переподключение...';
    notifyListeners();
    _tryReconnect();
  }

  Future<void> _tryReconnect() async {
    if (!_isReconnecting || _lastConnectedDevice == null) return;

    _reconnectAttempts++;
    debugPrint(
      '=== [BLE] Переподключение $_reconnectAttempts/$_maxReconnectAttempts ===',
    );
    _statusMessage =
        'Переподключение ($_reconnectAttempts/$_maxReconnectAttempts)...';
    notifyListeners();

    try {
      if (_lastConnectedDevice!.isConnected) {
        // Уже подключены
        _isConnected = true;
        _isReconnecting = false;
        _statusMessage = 'Переподключено';
        notifyListeners();
        await _resubscribeToHeartRate();
        return;
      }

      await _lastConnectedDevice!.connect(timeout: const Duration(seconds: 10));
      _isConnected = true;
      _isReconnecting = false;
      _statusMessage = 'Переподключено';
      notifyListeners();

      await _resubscribeToHeartRate();

      // Читаем батарею заново
      final services = await _lastConnectedDevice!.discoverServices();
      await _readBattery(services);

      debugPrint('=== [BLE] Переподключение успешно ===');
    } catch (e) {
      debugPrint('=== [BLE] Ошибка переподключения: $e ===');
      if (_reconnectAttempts >= _maxReconnectAttempts) {
        _isReconnecting = false;
        _errorMessage = 'Не удалось переподключиться к пульсометру';
        _statusMessage = 'Ошибка переподключения';
        notifyListeners();
      } else {
        _reconnectTimer?.cancel();
        _reconnectTimer = Timer(const Duration(seconds: 2), () {
          _tryReconnect();
        });
      }
    }
  }

  Future<void> _resubscribeToHeartRate() async {
    if (_lastConnectedDevice == null) return;

    try {
      final services = await _lastConnectedDevice!.discoverServices();
      for (final service in services) {
        if (service.uuid == heartRateServiceUuid) {
          for (final characteristic in service.characteristics) {
            if (characteristic.uuid == heartRateMeasurementUuid) {
              _heartRateCharacteristic = characteristic;
              break;
            }
          }
        }
      }

      if (_heartRateCharacteristic != null) {
        await _hrSubscription?.cancel();
        await _heartRateCharacteristic!.setNotifyValue(true);
        _hrSubscription = _heartRateCharacteristic!.onValueReceived.listen((
          value,
        ) {
          _parseHeartRate(value);
        });
        debugPrint('=== [BLE] Переподписка на пульс успешна ===');
      }
    } catch (e) {
      debugPrint('=== [BLE] Ошибка переподписки: $e ===');
    }
  }

  /// ============================================================
  /// Отключение
  /// ============================================================
  Future<void> disconnect() async {
    _manualDisconnect = true;
    _isReconnecting = false;
    _reconnectTimer?.cancel();
    _lastConnectedDevice = null;

    await _hrSubscription?.cancel();
    _hrSubscription = null;
    await _connectionSubscription?.cancel();
    _connectionSubscription = null;
    await _device?.disconnect();
    _device = null;
    _heartRateCharacteristic = null;
    _isConnected = false;
    _isScanning = false;
    _currentHeartRate = 0;
    _batteryLevel = null;
    _statusMessage = 'Отключено';
    notifyListeners();
  }

  @override
  void dispose() {
    _reconnectTimer?.cancel();
    _hrSubscription?.cancel();
    _scanSubscription?.cancel();
    _connectionSubscription?.cancel();
    _device?.disconnect();
    super.dispose();
  }
}
