import 'package:flutter/material.dart';

void main() {
  runApp(const MdReaderApp());
}

class MdReaderApp extends StatelessWidget {
  const MdReaderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MD Reader',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
        useMaterial3: true,
      ),
      home: const Scaffold(
        body: Center(
          child: Text('MD Reader / Editor'),
        ),
      ),
    );
  }
}
