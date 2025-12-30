import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../services/ble_service.dart';
import 'history_page.dart';

class ControlPage extends StatefulWidget {
  final String playerName;
  final File? avatarImage;

  const ControlPage({
    Key? key,
    required this.playerName,
    this.avatarImage,
  }) : super(key: key);

  @override
  State<ControlPage> createState() => _ControlPageState();
}

class _ControlPageState extends State<ControlPage> {
  final BleService _bleService = BleService();

  StreamSubscription<String>? _statusSub;
  StreamSubscription<int>? _scoreSub;

  String _status = '';
  int _currentScore = 0;

  @override
  void initState() {
    super.initState();

    _statusSub = _bleService.statusStream.listen((msg) {
      if (!mounted) return;
      setState(() => _status = msg);
    });

    _scoreSub = _bleService.scoreStream.listen((score) {
      if (!mounted) return;
      print('[ControlPage] 🎯 收到分數更新：$score');  // ✅ debug
      setState(() => _currentScore = score);
    });
  }

  Future<void> _sendCommand(String cmd) async {
    await _bleService.writeCommand(cmd);
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _scoreSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel'),
        backgroundColor: Colors.orangeAccent,
        actions: [
          IconButton(
            icon: const Icon(Icons.leaderboard),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => HistoryPage(
                    currentPlayer: widget.playerName,
                    currentAvatar: widget.avatarImage,
                    currentScore: _currentScore,  // ✅ 傳遞當前分數
                  ),
                ),
              );
            },
            tooltip: '歷年成績',
          ),
        ],
      ),
      body: Column(
        children: [
          // 玩家資訊區
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.orange.shade200, Colors.deepOrange.shade300],
              ),
            ),
            child: Row(
              children: [
                // 大頭照
                CircleAvatar(
                  radius: 32,
                  backgroundImage: widget.avatarImage != null
                      ? FileImage(widget.avatarImage!)
                      : null,
                  child: widget.avatarImage == null
                      ? const Icon(Icons.person, size: 36)
                      : null,
                ),
                const SizedBox(width: 16),

                // 玩家名 + ESP32 狀態
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '玩家：${widget.playerName}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ESP32：$_status',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white70,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 分數顯示
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.purple.shade300, Colors.blue.shade300],
              ),
            ),
            child: Text(
              '目前分數：$_currentScore 分',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),

          const SizedBox(height: 12),

          // 控制按鈕區域
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Column(
                children: [
                  Row(
                    children: [
                      _buildWideButton('暫停', 'pause', Colors.orange),
                      const SizedBox(width: 12),
                      _buildWideButton('開始', 'start', Colors.teal),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildFullWidthButton('旋轉', 'rotate', Colors.purple),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _buildWideButton('左', 'right', Colors.blue),
                      const SizedBox(width: 12),
                      _buildWideButton('右', 'left', Colors.blue),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildFullWidthButton('下', 'down', Colors.green),
                  const SizedBox(height: 12),
                  _buildFullWidthButton('超級向下', 'superdown', Colors.red),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWideButton(String label, String cmd, Color color) {
    return Expanded(
      child: ElevatedButton(
        onPressed: () => _sendCommand(cmd),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          padding: const EdgeInsets.symmetric(vertical: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 4,
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildFullWidthButton(String label, String cmd, Color color) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: () => _sendCommand(cmd),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          padding: const EdgeInsets.symmetric(vertical: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 4,
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
