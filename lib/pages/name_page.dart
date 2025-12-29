import 'package:flutter/material.dart';
import '../services/ble_service.dart';
import 'control_page.dart';

class NamePage extends StatefulWidget {
  const NamePage({Key? key}) : super(key: key);

  @override
  State<NamePage> createState() => _NamePageState();
}

class _NamePageState extends State<NamePage> {
  final BleService _bleService = BleService();
  final TextEditingController _nameController = TextEditingController();
  String _status = '';

  @override
  void initState() {
    super.initState();
    _bleService.statusStream.listen((msg) {
      if (mounted) setState(() => _status = msg);
    });
  }

  Future<void> _confirmName() async {
    String name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _status = '請輸入姓名');
      return;
    }
    if (name.length > 20) {
      setState(() => _status = '姓名不可超過 20 字元');
      return;
    }

    await _bleService.writeName(name);

    if (mounted) {
      // 進入第 3 頁（控制頁）
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ControlPage(playerName: name)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tetris BLE - 第 2 頁'),
        backgroundColor: Colors.greenAccent,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.person, size: 80, color: Colors.green),
              const SizedBox(height: 20),
              const Text(
                '輸入姓名',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: '玩家姓名（1-20字）',
                  border: OutlineInputBorder(),
                ),
                maxLength: 20,
              ),
              const SizedBox(height: 12),
              Text(
                _status,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Colors.red),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _confirmName,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  textStyle: const TextStyle(fontSize: 18),
                ),
                child: const Text('確定'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }
}
