import 'package:flutter/material.dart';
import 'pages/ble_connect_page.dart';

void main() {
  runApp(const TetrisBleApp());
}

class TetrisBleApp extends StatelessWidget {
  const TetrisBleApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tetris BLE Controller',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const BleConnectPage(), // 啟動頁：第 1 頁（藍牙連線）
    );
  }
}
