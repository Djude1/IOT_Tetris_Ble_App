import 'package:flutter/material.dart';
import '../services/ble_service.dart';
import 'history_page.dart';

class ControlPage extends StatefulWidget {
  final String playerName;
  const ControlPage({Key? key, required this.playerName}) : super(key: key);

  @override
  State<ControlPage> createState() => _ControlPageState();
}

class _ControlPageState extends State<ControlPage> {
  final BleService _bleService = BleService();
  String _status = '';

  @override
  void initState() {
    super.initState();
    _bleService.statusStream.listen((msg) {
      if (mounted) setState(() => _status = msg);
    });
  }

  Future<void> _sendCommand(String cmd) async {
    await _bleService.writeCommand(cmd);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tetris BLE - 第 3 頁（控制）'),
        backgroundColor: Colors.orangeAccent,
        actions: [
          // 右上角按鈕：前往第 4 頁（歷年成績）
          IconButton(
            icon: const Icon(Icons.leaderboard),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HistoryPage()),
              );
            },
            tooltip: '歷年成績',
          ),
        ],
      ),
      body: Column(
        children: [
          // 顯示玩家姓名與狀態
          Container(
            width: double.infinity,
            color: Colors.orangeAccent.withOpacity(0.2),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  '玩家：${widget.playerName}',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  _status,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: Colors.black87),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 控制按鈕區
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 第 1 排：左、旋轉、右
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildControlButton('左', 'left', Colors.blue),
                      _buildControlButton('旋轉', 'rotate', Colors.purple),
                      _buildControlButton('右', 'right', Colors.blue),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 第 2 排：下、超級向下
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildControlButton('下', 'down', Colors.green),
                      _buildControlButton('超級\n向下', 'superdown', Colors.red),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 第 3 排：暫停、開始
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildControlButton('暫停', 'pause', Colors.orange),
                      _buildControlButton('開始', 'start', Colors.teal),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlButton(String label, String cmd, Color color) {
    return ElevatedButton(
      onPressed: () => _sendCommand(cmd),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}
