/// 排行榜單筆資料模型（對應 Node-RED /api/ranking 回傳格式）
class RankingEntry {
  final int rank;
  final String player;
  final int score;
  final String time;

  RankingEntry({
    required this.rank,
    required this.player,
    required this.score,
    required this.time,
  });

  factory RankingEntry.fromJson(Map<String, dynamic> json) {
    return RankingEntry(
      rank: json['rank'] as int,
      player: json['player'] as String,
      score: json['score'] as int,
      time: json['time'] as String,
    );
  }
}
