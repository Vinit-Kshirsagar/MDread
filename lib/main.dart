import 'package:flutter/material.dart';

void main() {
  runApp(const MDreadApp());
}

class MDreadApp extends StatelessWidget {
  const MDreadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MDread',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
        useMaterial3: true,
      ),
      home: const Scaffold(
        body: Center(
          child: Text('MDread'),
        ),
      ),
    );
  }
}
