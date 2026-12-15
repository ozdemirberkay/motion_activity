import 'package:flutter/material.dart';
import 'package:motion_activity/motion_activity.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  String _status = 'Checking...';

  @override
  void initState() {
    super.initState();
    _checkAvailability();
  }

  Future<void> _checkAvailability() async {
    String status;
    try {
      final available = await ActivityRecognition.instance.isAvailable();
      status = available ? 'Available' : 'Not available';
    } catch (error) {
      status = 'Error: $error';
    }
    if (!mounted) return;
    setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('motion_activity example')),
        body: Center(child: Text('Activity recognition: $_status')),
      ),
    );
  }
}
