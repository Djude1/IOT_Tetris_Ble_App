/// 排行榜單筆資料模型
class RankingEntry {
  final int rank;
  final String player;
  final int score;
  final String time;
  final String? avatar;  // base64 圖片
  final int firstPlaceCount;  // 第一名次數

  RankingEntry({
    required this.rank,
    required this.player,
    required this.score,
    required this.time,
    this.avatar,
    this.firstPlaceCount = 0,
  });

  factory RankingEntry.fromJson(Map<String, dynamic> json) {
    return RankingEntry(
      rank: json['rank'] as int,
      player: json['player'] as String,
      score: json['score'] as int,
      time: json['time'] as String,
      avatar: json['avatar'] as String?,
      firstPlaceCount: json['firstPlaceCount'] as int? ?? 0,
    );
  }
}
