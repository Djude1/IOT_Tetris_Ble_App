import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:typed_data';

import '../services/mqtt_ranking_service.dart';
import '../models/ranking_model.dart';

class HistoryPage extends StatefulWidget {
  final String? currentPlayer;
  final File? currentAvatar;
  final int? currentScore;  // ✅ 新增：當前分數

  const HistoryPage({
    Key? key,
    this.currentPlayer,
    this.currentAvatar,
    this.currentScore,  // ✅ 新增
  }) : super(key: key);

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final MqttRankingService _mqttService = MqttRankingService();

  List<RankingEntry> _rankings = [];
  bool _loading = true;
  String _error = '';
  String _debugInfo = '';

  late final StreamSubscription<List<RankingEntry>> _rankingSub;

  // 當前玩家的排名資訊
  RankingEntry? _currentPlayerRank;
  int? _currentPlayerRankPosition;

  @override
  void initState() {
    super.initState();
    _connectMqtt();
  }

  Future<void> _connectMqtt() async {
    setState(() {
      _loading = true;
      _error = '';
      _debugInfo = '';
    });

    bool success = await _mqttService.connect();

    if (!success) {
      setState(() {
        _error = '無法連接 MQTT（MQTTGO.io）';
        _loading = false;
        _debugInfo = '請確認網路連線';
      });
      return;
    }

    setState(() => _debugInfo = 'MQTT 已連線，等待 Tetris/Ranking...');

    _rankingSub = _mqttService.rankingStream.listen((rankings) {
      if (!mounted) return;

      // 1. 先排序（分數高→低，同分數時間新→舊）
      final sortedRankings = _sortRankings(rankings);

      // 2. 去重（同名只保留最高分）
      final deduplicatedRankings = _deduplicateByName(sortedRankings);

      setState(() {
        _rankings = deduplicatedRankings;
        _loading = false;
        _debugInfo =
        '收到 ${rankings.length} 筆排行資料，去重後 ${deduplicatedRankings.length} 筆';

        // 3. 查找當前玩家的最佳成績排名
        if (widget.currentPlayer != null) {
          _findCurrentPlayerRank();
        }
      });
    });

    Future.delayed(const Duration(seconds: 10), () {
      if (mounted && _rankings.isEmpty && !_loading) {
        setState(() {
          _debugInfo = 'Node-RED 可能尚未發布 Tetris/Ranking\n請先完成一次遊戲';
        });
      }
    });
  }

  /// 排序：分數高→低，同分數時間新→舊
  List<RankingEntry> _sortRankings(List<RankingEntry> rankings) {
    final sorted = List<RankingEntry>.from(rankings);
    sorted.sort((a, b) {
      final scoreCompare = b.score.compareTo(a.score);
      if (scoreCompare != 0) return scoreCompare;

      try {
        final timeA = DateTime.parse(a.time.replaceAll(' ', 'T'));
        final timeB = DateTime.parse(b.time.replaceAll(' ', 'T'));
        return timeB.compareTo(timeA);
      } catch (e) {
        return 0;
      }
    });
    return sorted;
  }

  /// 去重：同名只保留最高分
  List<RankingEntry> _deduplicateByName(List<RankingEntry> rankings) {
    final Map<String, RankingEntry> uniquePlayers = {};

    for (var entry in rankings) {
      if (!uniquePlayers.containsKey(entry.player) ||
          entry.score > uniquePlayers[entry.player]!.score) {
        uniquePlayers[entry.player] = entry;
      }
    }

    // 重新排序並編號
    final deduplicated = uniquePlayers.values.toList();
    deduplicated.sort((a, b) {
      final scoreCompare = b.score.compareTo(a.score);
      if (scoreCompare != 0) return scoreCompare;

      try {
        final timeA = DateTime.parse(a.time.replaceAll(' ', 'T'));
        final timeB = DateTime.parse(b.time.replaceAll(' ', 'T'));
        return timeB.compareTo(timeA);
      } catch (e) {
        return 0;
      }
    });

    // 重新編號 rank
    for (int i = 0; i < deduplicated.length; i++) {
      deduplicated[i] = RankingEntry(
        rank: i + 1,
        player: deduplicated[i].player,
        score: deduplicated[i].score,
        time: deduplicated[i].time,
        avatar: deduplicated[i].avatar,
        firstPlaceCount: deduplicated[i].firstPlaceCount,
      );
    }

    return deduplicated;
  }

  /// 找到當前玩家在排行榜中的排名
  void _findCurrentPlayerRank() {
    if (widget.currentPlayer == null) return;

    try {
      _currentPlayerRank = _rankings.firstWhere(
            (entry) => entry.player == widget.currentPlayer,
      );
      _currentPlayerRankPosition = _currentPlayerRank!.rank;
    } catch (e) {
      _currentPlayerRank = null;
      _currentPlayerRankPosition = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('歷年成績排行榜'),
        backgroundColor: Colors.deepPurpleAccent,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _mqttService.disconnect();
              _connectMqtt();
            },
            tooltip: '重新整理',
          ),
        ],
      ),
      body: _loading
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(_debugInfo, style: const TextStyle(fontSize: 14)),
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
              const Icon(Icons.error_outline,
                  size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(_error, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(_debugInfo,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  _mqttService.disconnect();
                  _connectMqtt();
                },
                child: const Text('重試'),
              ),
            ],
          ),
        ),
      )
          : _rankings.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.inbox, size: 80, color: Colors.grey),
            const SizedBox(height: 16),
            const Text('目前無排行資料',
                style: TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            Text(_debugInfo,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 14, color: Colors.grey)),
            const SizedBox(height: 16),
            const Text(
              '提示：請先在 ESP32 上完成一次遊戲\nNode-RED 會自動發布排行榜',
              textAlign: TextAlign.center,
              style:
              TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      )
          : Column(
        children: [
          // 顯示當前玩家資訊卡片
          if (widget.currentPlayer != null)
            _buildCurrentPlayerCard(),

          // 排行榜標題
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              '🏆 全員排行榜 (${_rankings.length} 位玩家) 🏆',
              style: const TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),

          // 排行榜列表
          Expanded(
            child: ListView.builder(
              itemCount: _rankings.length,
              itemBuilder: (context, index) {
                final entry = _rankings[index];
                final isCurrentPlayer =
                    entry.player == widget.currentPlayer;

                return Card(
                  margin: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 6),
                  color: isCurrentPlayer
                      ? Colors.orange.shade50
                      : null,
                  child: ListTile(
                    leading: _buildAvatar(entry.avatar, 22,
                        _getRankColor(entry.rank)),
                    title: Row(
                      children: [
                        // 排名徽章
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _getRankColor(entry.rank),
                            borderRadius:
                            BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${entry.rank}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // 玩家名稱
                        Expanded(
                          child: Text(
                            entry.player,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: isCurrentPlayer
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                            ),
                          ),
                        ),

                        // 第一名次數
                        if (entry.firstPlaceCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade100,
                              borderRadius:
                              BorderRadius.circular(8),
                            ),
                            child: Text(
                              '🥇×${entry.firstPlaceCount}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.amber,
                              ),
                            ),
                          ),
                      ],
                    ),
                    subtitle: Text(
                      '時間：${entry.time}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: Text(
                      '${entry.score} 分',
                      style: const TextStyle(
                        fontSize: 16,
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

  /// ✅ 建立當前玩家資訊卡片（顯示歷史最佳 + 當前分數）
  Widget _buildCurrentPlayerCard() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.orangeAccent, Colors.deepOrangeAccent],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // 排名數字
          Column(
            children: [
              const Text(
                '我的排名',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              Text(
                _currentPlayerRankPosition != null
                    ? '$_currentPlayerRankPosition'
                    : '-',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(width: 24),

          // 大頭照
          _buildCurrentPlayerAvatar(),
          const SizedBox(width: 16),

          // 玩家資訊
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 玩家名稱
                Text(
                  widget.currentPlayer!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),

                // ✅ 歷史最佳分數
                Row(
                  children: [
                    const Icon(Icons.emoji_events,
                        color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      _currentPlayerRank != null
                          ? '最佳 ${_currentPlayerRank!.score} 分'
                          : '尚未有成績',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),

                // ✅ 當前遊戲分數
                if (widget.currentScore != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.videogame_asset,
                            color: Colors.white70, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          '本局 ${widget.currentScore} 分',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 建立當前玩家的本地大頭照
  Widget _buildCurrentPlayerAvatar() {
    if (widget.currentAvatar != null && widget.currentAvatar!.existsSync()) {
      return CircleAvatar(
        radius: 30,
        backgroundImage: FileImage(widget.currentAvatar!),
      );
    }

    if (_currentPlayerRank?.avatar != null &&
        _currentPlayerRank!.avatar!.isNotEmpty) {
      return _buildAvatar(_currentPlayerRank!.avatar, 30, Colors.white);
    }

    return const CircleAvatar(
      radius: 30,
      backgroundColor: Colors.white,
      child: Icon(Icons.person, size: 36, color: Colors.orange),
    );
  }

  /// 建立大頭照 Widget（從 base64 解碼）
  Widget _buildAvatar(String? avatarBase64, double radius, Color bgColor) {
    if (avatarBase64 != null && avatarBase64.isNotEmpty) {
      try {
        String base64String = avatarBase64;
        if (base64String.startsWith('data:image')) {
          base64String = base64String.split(',')[1];
        }

        Uint8List bytes = base64Decode(base64String);
        return CircleAvatar(
          radius: radius,
          backgroundImage: MemoryImage(bytes),
        );
      } catch (e) {
        print('解析大頭照失敗: $e');
      }
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: bgColor,
      child: Icon(Icons.person, size: radius * 1.2, color: Colors.white),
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
    _rankingSub.cancel();
    _mqttService.disconnect();
    super.dispose();
  }
}
