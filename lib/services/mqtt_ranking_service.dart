import 'dart:async';
import 'dart:convert';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import '../models/ranking_model.dart';

/// MQTT 排行榜服務（訂閱 Tetris/Ranking）
class MqttRankingService {
  static final MqttRankingService _instance = MqttRankingService._internal();
  factory MqttRankingService() => _instance;
  MqttRankingService._internal();

  MqttServerClient? client;
  final StreamController<List<RankingEntry>> _rankingController =
  StreamController<List<RankingEntry>>.broadcast();

  Stream<List<RankingEntry>> get rankingStream => _rankingController.stream;

  /// 連接到 MQTTGO.io 並訂閱 Tetris/Ranking
  Future<bool> connect() async {
    try {
      client = MqttServerClient('MQTTGO.io', 'FlutterApp-${DateTime.now().millisecondsSinceEpoch}');
      client!.port = 1883;
      client!.keepAlivePeriod = 60;
      client!.logging(on: false);

      final connMessage = MqttConnectMessage()
          .withClientIdentifier('FlutterApp-${DateTime.now().millisecondsSinceEpoch}')
          .startClean()
          .withWillQos(MqttQos.atMostOnce);

      client!.connectionMessage = connMessage;
      await client!.connect();

      if (client!.connectionStatus!.state == MqttConnectionState.connected) {
        print('[MQTT] 已連線到 MQTTGO.io');

        // 訂閱 Tetris/Ranking
        client!.subscribe('Tetris/Ranking', MqttQos.atLeastOnce);

        // 監聽訊息
        client!.updates!.listen((List<MqttReceivedMessage<MqttMessage>> messages) {
          for (var msg in messages) {
            final recMess = msg.payload as MqttPublishMessage;
            final payload = MqttPublishPayload.bytesToStringAsString(recMess.payload.message);

            try {
              List<dynamic> list = json.decode(payload);
              List<RankingEntry> rankings = list.map((e) => RankingEntry.fromJson(e)).toList();
              _rankingController.add(rankings);
            } catch (e) {
              print('[MQTT] 解析排行榜失敗: $e');
            }
          }
        });

        return true;
      } else {
        print('[MQTT] 連線失敗：${client!.connectionStatus}');
        return false;
      }
    } catch (e) {
      print('[MQTT] 連線錯誤: $e');
      return false;
    }
  }

  /// 斷線
  void disconnect() {
    client?.disconnect();
  }

  void dispose() {
    _rankingController.close();
  }
}
