import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/ranking_model.dart';

/// API 服務（Node-RED /api/ranking）
class ApiService {
  // ⚠️ 注意：127.0.0.1 是手機本機，若 Node-RED 在電腦或其他設備，請改成實際 IP（例如 192.168.x.x）
  static const String baseUrl = 'http://127.0.0.1:1880';

  /// 取得前十名排行榜
  Future<List<RankingEntry>> fetchRanking() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/ranking'),
        headers: {'Content-Type': 'application/json; charset=utf-8'},
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(utf8.decode(response.bodyBytes));
        if (data['ok'] == true && data['ranking'] != null) {
          List<dynamic> list = data['ranking'];
          return list.map((e) => RankingEntry.fromJson(e)).toList();
        }
      }
      return [];
    } catch (e) {
      print('fetchRanking error: $e');
      return [];
    }
  }
}
