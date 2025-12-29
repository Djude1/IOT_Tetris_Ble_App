import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/ble_service.dart';
import 'name_page.dart';

class BleConnectPage extends StatefulWidget {
  const BleConnectPage({Key? key}) : super(key: key);

  @override
  State<BleConnectPage> createState() => _BleConnectPageState();
}

class _BleConnectPageState extends State<BleConnectPage> {
  final BleService _bleService = BleService();
  String _status = '尚未連線';
  bool _isConnecting = false;

  @override
  void initState() {
    super.initState();
    _bleService.statusStream.listen((msg) {
      if (mounted) setState(() => _status = msg);
    });
  }

  Future<void> _requestPermissions() async {
    // Android 12+ 需要 BLUETOOTH_SCAN / BLUETOOTH_CONNECT
    Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.location,
    ].request();

    bool allGranted = statuses.values.every((status) => status.isGranted);
    if (!allGranted) {
      setState(() => _status = '權限被拒絕，請至設定開啟藍牙權限');
    }
  }

  Future<void> _connect() async {
    setState(() {
      _isConnecting = true;
      _status = '掃描中...';
    });

    await _requestPermissions();

    bool success = await _bleService.scanAndConnect();
    setState(() => _isConnecting = false);

    if (success && mounted) {
      // 連線成功，進入第 2 頁（輸入姓名）
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const NamePage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tetris BLE - 第 1 頁'),
        backgroundColor: Colors.blueAccent,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.bluetooth, size: 80, color: Colors.blue),
              const SizedBox(height: 20),
              Text(
                '藍牙狀態',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                _status,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, color: Colors.black87),
              ),
              const SizedBox(height: 40),
              ElevatedButton.icon(
                onPressed: _isConnecting ? null : _connect,
                icon: const Icon(Icons.bluetooth_searching),
                label: Text(_isConnecting ? '連線中...' : '連接 Tetris-ESP32'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  textStyle: const TextStyle(fontSize: 18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
