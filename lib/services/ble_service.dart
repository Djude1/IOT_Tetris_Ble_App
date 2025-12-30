import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// BLE 服務封裝（對應 ESP32 Tetris-ESP32）
class BleService {
  static final BleService _instance = BleService._internal();
  factory BleService() => _instance;
  BleService._internal();

  // ESP32 程式內定義的 UUID（只有 3 個！）
  static const String serviceUuid = 'b1d2f000-7c1a-4b4a-9b2f-111111111111';
  static const String cmdUuid = 'b1d2f001-7c1a-4b4a-9b2f-111111111111';
  static const String nameUuid = 'b1d2f002-7c1a-4b4a-9b2f-111111111111';
  static const String statusUuid = 'b1d2f003-7c1a-4b4a-9b2f-111111111111';

  BluetoothDevice? connectedDevice;
  BluetoothCharacteristic? cmdChar;
  BluetoothCharacteristic? nameChar;
  BluetoothCharacteristic? statusChar;

  final StreamController<String> _statusController =
  StreamController.broadcast();
  Stream<String> get statusStream => _statusController.stream;

  final StreamController<int> _scoreController = StreamController.broadcast();
  Stream<int> get scoreStream => _scoreController.stream;

  /// 掃描並連接到 Tetris-ESP32
  Future<bool> scanAndConnect() async {
    try {
      _statusController.add('開始掃描...');

      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 5));

      BluetoothDevice? foundDevice;

      await for (var results in FlutterBluePlus.scanResults) {
        for (var scanResult in results) {
          if (scanResult.device.platformName == 'Tetris-ESP32') {
            foundDevice = scanResult.device;
            await FlutterBluePlus.stopScan();
            break;
          }
        }
        if (foundDevice != null) break;
      }

      await FlutterBluePlus.stopScan();

      if (foundDevice == null) {
        _statusController.add('找不到 Tetris-ESP32');
        return false;
      }

      connectedDevice = foundDevice;
      _statusController.add('找到設備，正在連線...');

      await connectedDevice!.connect(timeout: const Duration(seconds: 10));
      _statusController.add('已連線到 ${connectedDevice!.platformName}');

      List<BluetoothService> services =
      await connectedDevice!.discoverServices();

      for (var service in services) {
        if (service.uuid.toString().toLowerCase() == serviceUuid.toLowerCase()) {
          for (var char in service.characteristics) {
            String charUuid = char.uuid.toString().toLowerCase();

            if (charUuid == cmdUuid.toLowerCase()) {
              cmdChar = char;
              print('[BLE] ✓ 找到 CMD characteristic');
            } else if (charUuid == nameUuid.toLowerCase()) {
              nameChar = char;
              print('[BLE] ✓ 找到 NAME characteristic');
            } else if (charUuid == statusUuid.toLowerCase()) {
              statusChar = char;
              print('[BLE] ✓ 找到 STATUS characteristic');

              // ✅ 訂閱 ESP32 status notify（包含分數）
              await statusChar!.setNotifyValue(true);

              statusChar!.lastValueStream.listen((value) {
                if (value.isNotEmpty) {
                  String msg = String.fromCharCodes(value);

                  // ✅ 解析分數訊息（格式：SCORE:123）
                  if (msg.startsWith('SCORE:')) {
                    try {
                      int score = int.parse(msg.substring(6));
                      print('[BLE] 📊 收到分數：$score');
                      _scoreController.add(score);
                    } catch (e) {
                      print('[BLE] ⚠ 分數解析失敗：$msg');
                    }
                  } else {
                    // 一般狀態訊息
                    print('[BLE] 💬 狀態：$msg');
                    _statusController.add(msg);
                  }
                }
              });
            }
          }
        }
      }

      if (cmdChar == null || nameChar == null || statusChar == null) {
        _statusController.add('characteristic 缺失，請檢查 ESP32 程式');
        return false;
      }

      _statusController.add('BLE characteristic 已就緒');
      return true;
    } catch (e) {
      _statusController.add('連線失敗: $e');
      return false;
    }
  }

  /// 斷線
  Future<void> disconnect() async {
    if (connectedDevice != null) {
      await connectedDevice!.disconnect();
      connectedDevice = null;
      cmdChar = null;
      nameChar = null;
      statusChar = null;
      _statusController.add('已斷線');
    }
  }

  /// 寫入玩家姓名
  Future<void> writeName(String name) async {
    if (nameChar == null) {
      _statusController.add('NAME characteristic 不可用');
      return;
    }

    await nameChar!.write(name.codeUnits, withoutResponse: false);
    _statusController.add('姓名已發送: $name');
  }

  /// 寫入遊戲控制指令
  Future<void> writeCommand(String cmd) async {
    if (cmdChar == null) {
      _statusController.add('CMD characteristic 不可用');
      return;
    }

    await cmdChar!.write(cmd.codeUnits, withoutResponse: false);
  }

  void dispose() {
    _statusController.close();
    _scoreController.close();
  }
}
