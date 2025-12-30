import 'dart:async';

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

  late final StreamSubscription<String> _statusSub;

  String _status = '尚未連線';
  bool _isConnecting = false;

  static const String _adminUser = '666';
  static const String _adminPass = '666';

  @override
  void initState() {
    super.initState();

    _statusSub = _bleService.statusStream.listen((msg) {
      if (!mounted) return;
      setState(() => _status = msg);
    });
  }

  /// ✅ 改回舊版：簡化的權限請求（不檢查返回值）
  Future<void> _requestPermissions() async {
    try {
      await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.location,
      ].request();
    } catch (e) {
      print('[權限請求] $e');
    }
  }

  Future<void> _connect() async {
    if (!mounted) return;

    setState(() {
      _isConnecting = true;
      _status = '請求權限中...';
    });

    // ✅ 先請求權限（不檢查結果）
    await _requestPermissions();

    if (!mounted) return;

    setState(() => _status = '掃描中...');

    // ✅ 直接掃描連接
    bool success = await _bleService.scanAndConnect();

    if (!mounted) return;

    setState(() => _isConnecting = false);

    if (success) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const NamePage()),
      );
    }
  }

  Future<void> _showAdminDialog() async {
    final userController = TextEditingController();
    final passController = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Admin 模式'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: userController,
                decoration: const InputDecoration(
                  labelText: '帳號',
                  hintText: '666',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: '密碼',
                  hintText: '666',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () {
                final u = userController.text.trim();
                final p = passController.text.trim();
                Navigator.pop(ctx, (u == _adminUser && p == _adminPass));
              },
              child: const Text('登入'),
            ),
          ],
        );
      },
    );

    userController.dispose();
    passController.dispose();

    if (!mounted) return;

    if (ok == true) {
      // ✅ Admin 模式跳過藍牙，直接進入 NamePage
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const NamePage()),
      );
    } else if (ok == false) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('帳號或密碼錯誤')),
      );
    }
  }

  @override
  void dispose() {
    _statusSub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('藍芽連接'),
        backgroundColor: Colors.blueAccent,
        actions: [
          IconButton(
            tooltip: 'Admin 模式（跳過藍牙）',
            icon: const Icon(Icons.admin_panel_settings),
            onPressed: _showAdminDialog,
          ),
        ],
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
                  padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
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
