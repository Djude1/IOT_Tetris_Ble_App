import 'package:flutter/material.dart';
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:math' show min;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:typed_data/typed_data.dart' as td;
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
  final ImagePicker _picker = ImagePicker();
  String _status = '';
  File? _avatarImage;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _bleService.statusStream.listen((msg) {
      if (mounted) setState(() => _status = msg);
    });
    _loadSavedData();
  }

  Future<void> _loadSavedData() async {
    final prefs = await SharedPreferences.getInstance();
    String? savedName = prefs.getString('player_name');
    String? savedAvatarPath = prefs.getString('avatar_path');

    if (savedName != null) {
      _nameController.text = savedName;
    }

    if (savedAvatarPath != null && File(savedAvatarPath).existsSync()) {
      setState(() => _avatarImage = File(savedAvatarPath));
    }
  }

  Future<void> _saveData(String name, String? imagePath) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('player_name', name);
    if (imagePath != null) {
      await prefs.setString('avatar_path', imagePath);
    }
  }

  // 強力壓縮（目標：< 50KB）
  Future<File?> _compressImage(File file) async {
    try {
      final dir = await getTemporaryDirectory();
      final targetPath = path.join(
          dir.path,
          'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg'
      );

      // 第一次壓縮：200x200, 品質 65
      var result = await FlutterImageCompress.compressAndGetFile(
        file.absolute.path,
        targetPath,
        quality: 65,
        minWidth: 200,
        minHeight: 200,
        format: CompressFormat.jpeg,
      );

      if (result != null) {
        final size = await result.length();
        print('[壓縮] 第一次壓縮：$size bytes');

        // 如果還超過 100KB，再壓一次
        if (size > 100000) {
          final targetPath2 = path.join(dir.path, 'avatar_final.jpg');
          result = await FlutterImageCompress.compressAndGetFile(
            result.path,
            targetPath2,
            quality: 50,
            minWidth: 150,
            minHeight: 150,
            format: CompressFormat.jpeg,
          );
          if (result != null) {
            print('[壓縮] 第二次壓縮：${await result.length()} bytes');
          }
        }
        return result != null ? File(result.path) : null;
      }
      return null;
    } catch (e) {
      print('[壓縮失敗] $e');
      return null;
    }
  }

  Future<void> _pickImage() async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
      );

      if (pickedFile != null) {
        setState(() => _status = '正在處理圖片...');

        // 壓縮圖片
        File? compressed = await _compressImage(File(pickedFile.path));

        if (compressed != null) {
          final size = await compressed.length();
          setState(() {
            _avatarImage = compressed;
            _status = '圖片已優化（${(size/1024).toStringAsFixed(1)} KB）';
          });

          // 3 秒後清空狀態
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) setState(() => _status = '');
          });
        } else {
          setState(() => _status = '圖片處理失敗');
        }
      }
    } catch (e) {
      setState(() => _status = '選擇照片失敗: $e');
    }
  }

  // 上傳大頭照（返回成功/失敗）
  Future<bool> _uploadAvatar(String playerName, File imageFile) async {
    try {
      final fileSize = await imageFile.length();
      print('[上傳] 檔案大小：$fileSize bytes (${(fileSize/1024).toStringAsFixed(1)} KB)');

      List<int> imageBytes = await imageFile.readAsBytes();
      String base64Image = base64Encode(imageBytes);
      String dataUri = 'data:image/jpeg;base64,$base64Image';

      print('[上傳] base64 長度：${base64Image.length}');

      final data = {
        'player': playerName,
        'avatar': dataUri,
      };

      String payload = jsonEncode(data);

      // Debug：檢查 JSON 內容
      print('[DEBUG] payload 前 100 字元: ${payload.substring(0, min(100, payload.length))}');
      print('[DEBUG] playerName: $playerName');

      final client = MqttServerClient(
          'MQTTGO.io',
          'FlutterUpload-${DateTime.now().millisecondsSinceEpoch}'
      );
      client.port = 1883;
      client.keepAlivePeriod = 30;
      client.logging(on: false);

      final connMessage = MqttConnectMessage()
          .withClientIdentifier('FlutterUpload-${DateTime.now().millisecondsSinceEpoch}')
          .startClean()
          .withWillQos(MqttQos.atMostOnce);
      client.connectionMessage = connMessage;

      await client.connect();

      if (client.connectionStatus!.state == MqttConnectionState.connected) {
        final payloadBytes = utf8.encode(payload);
        final buffer = td.Uint8Buffer();
        buffer.addAll(payloadBytes);

        print('[DEBUG] buffer 長度: ${buffer.length}');

        final builder = MqttClientPayloadBuilder();
        builder.addBuffer(buffer);

        client.publishMessage('Tetris/Avatar', MqttQos.atLeastOnce, builder.payload!);

        await Future.delayed(const Duration(milliseconds: 800));
        client.disconnect();

        print('[MQTT] ✓ 大頭照已上傳');
        return true;
      } else {
        print('[ERROR] MQTT 連線失敗');
        return false;
      }
    } catch (e) {
      print('[MQTT] 上傳失敗: $e');
      return false;
    }
  }

  // ✅ 顯示加載對話框
  void _showLoadingDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => WillPopScope(
        onWillPop: () async => false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 20),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ 顯示結果對話框
  void _showResultDialog(bool success, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              success ? Icons.check_circle : Icons.error,
              color: success ? Colors.green : Colors.red,
            ),
            const SizedBox(width: 10),
            Text(success ? '上傳成功' : '上傳失敗'),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('確定'),
          ),
        ],
      ),
    );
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
    await _saveData(name, _avatarImage?.path);

    // ✅ 只在有照片時才上傳
    if (_avatarImage != null) {
      // 顯示加載對話框
      _showLoadingDialog('正在上傳大頭照...');

      try {
        bool success = await _uploadAvatar(name, _avatarImage!);

        // 關閉加載對話框
        if (mounted) Navigator.pop(context);

        // 顯示結果對話框
        if (success) {
          _showResultDialog(true, '大頭照已成功上傳到伺服器！');
        } else {
          _showResultDialog(false, 'MQTT 連線失敗，請檢查網路連線。');
        }

        // 等待 1.5 秒讓用戶看到結果
        await Future.delayed(const Duration(milliseconds: 1500));
        if (mounted) Navigator.pop(context); // 關閉結果對話框
      } catch (e) {
        if (mounted) Navigator.pop(context); // 關閉加載對話框
        _showResultDialog(false, '上傳過程發生錯誤：$e');
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) Navigator.pop(context);
      }
    } else {
      print('[確定] ℹ️ 未選擇大頭照，跳過上傳');
    }

    // 進入下一頁
    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ControlPage(
            playerName: name,
            avatarImage: _avatarImage,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('輸入姓名'),
        backgroundColor: Colors.greenAccent,
        automaticallyImplyLeading: true,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: _pickImage,
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 60,
                      backgroundImage: _avatarImage != null
                          ? FileImage(_avatarImage!)
                          : null,
                      child: _avatarImage == null
                          ? const Icon(Icons.person, size: 60, color: Colors.white)
                          : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(8),
                        child: const Icon(
                          Icons.camera_alt,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _avatarImage == null
                    ? '點擊上方圖示選擇照片（選填）'
                    : '✓ 已選擇照片',
                style: TextStyle(
                  fontSize: 12,
                  color: _avatarImage == null ? Colors.grey : Colors.green,
                  fontWeight: _avatarImage != null ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              const SizedBox(height: 24),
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
                style: const TextStyle(fontSize: 14, color: Colors.blue),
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
