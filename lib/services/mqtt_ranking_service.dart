import 'package:flutter/material.dart';
import '../services/mqtt_ranking_service.dart';
import '../models/ranking_model.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({Key? key}) : super(key: key);

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final MqttRankingService _mqttService = MqttRankingService();
  List<RankingEntry> _rankings = [];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _connectMqtt();
  }

  Future<void> _connectMqtt() async {
    setState(() {
      _loading = true;
      _error = '';
    });

    bool success = await _mqttService.connect();
    if (!success) {
      setState(() {
        _error = '無法連接 MQTT';
        _loading = false;
      });
      return;
    }

    _mqttService.rankingStream.listen((rankings) {
      if (mounted) {
        setState(() {
          _rankings = rankings;
          _loading = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tetris BLE - 第 4 頁（歷年成績）'),
        backgroundColor: Colors.deepPurpleAccent,
      ),
      body: _loading
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('正在連接 MQTT...', style: TextStyle(fontSize: 16)),
          ],
        ),
      )
          : _error.isNotEmpty
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(_error, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  setState(() => _loading = true);
                  _connectMqtt();
                },
                child: const Text('重試'),
              ),
            ],
          ),
        ),
      )
          : _rankings.isEmpty
          ? const Center(child: Text('目前無排行資料', style: TextStyle(fontSize: 18)))
          : Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text(
              '🏆 歷代前十名 🏆',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _rankings.length,
              itemBuilder: (context, index) {
                final entry = _rankings[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: _getRankColor(entry.rank),
                      child: Text(
                        '${entry.rank}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text(
                      entry.player,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text('時間：${entry.time}'),
                    trailing: Text(
                      '${entry.score} 分',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.deepOrange,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Color _getRankColor(int rank) {
    if (rank == 1) return Colors.amber;
    if (rank == 2) return Colors.grey;
    if (rank == 3) return Colors.brown;
    return Colors.blueGrey;
  }

  @override
  void dispose() {
    _mqttService.disconnect();
    super.dispose();
  }
}
