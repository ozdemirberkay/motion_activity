import 'dart:async';

import 'package:flutter/material.dart';
import 'package:motion_activity/motion_activity.dart';

void main() {
  runApp(const MaterialApp(home: ExamplePage()));
}

class ExamplePage extends StatefulWidget {
  const ExamplePage({super.key});

  @override
  State<ExamplePage> createState() => _ExamplePageState();
}

class _ExamplePageState extends State<ExamplePage> {
  static const _maxEvents = 200;
  static const _intervals = [
    Duration.zero,
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 30),
  ];

  final _recognition = ActivityRecognition.instance;
  late final AppLifecycleListener _lifecycle;

  bool? _available;
  ActivityPermission? _permission;
  Duration _interval = const Duration(seconds: 10);
  ActivityConfidence _minConfidence = ActivityConfidence.low;
  StreamSubscription<ActivityEvent>? _subscription;
  final List<ActivityEvent> _events = [];
  Object? _lastError;

  @override
  void initState() {
    super.initState();
    // The permission can change in system settings while the app is away.
    _lifecycle = AppLifecycleListener(onResume: _refreshStatus);
    _refreshStatus();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _lastError = error);
    }
  }

  Future<void> _refreshStatus() => _run(() async {
    final available = await _recognition.isAvailable();
    final permission = await _recognition.checkPermission();
    if (!mounted) return;
    setState(() {
      _available = available;
      _permission = permission;
    });
  });

  Future<void> _requestPermission() => _run(() async {
    final permission = await _recognition.requestPermission();
    if (mounted) setState(() => _permission = permission);
  });

  Future<void> _openSettings() => _run(() => _recognition.openAppSettings());

  Future<void> _configure({
    Duration? interval,
    ActivityConfidence? minConfidence,
  }) {
    setState(() {
      _interval = interval ?? _interval;
      _minConfidence = minConfidence ?? _minConfidence;
    });
    return _run(
      () => _recognition.configure(
        ActivityRecognitionConfig(
          interval: _interval,
          minConfidence: _minConfidence,
        ),
      ),
    );
  }

  void _start() {
    setState(() => _lastError = null);
    _subscription = _recognition.activityStream.listen(
      (event) => setState(() {
        _events.insert(0, event);
        if (_events.length > _maxEvents) _events.removeLast();
      }),
      onError: (Object error) => setState(() => _lastError = error),
      // Every error closes the stream; Start can be pressed again.
      onDone: () => setState(() => _subscription = null),
    );
    setState(() {});
  }

  Future<void> _stop() async {
    final subscription = _subscription;
    setState(() => _subscription = null);
    await subscription?.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final listening = _subscription != null;

    return Scaffold(
      appBar: AppBar(title: const Text('motion_activity example')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Section(
            title: 'Status',
            trailing: IconButton(
              tooltip: 'Refresh',
              onPressed: _refreshStatus,
              icon: const Icon(Icons.refresh),
            ),
            children: [
              Text('Available: ${_available ?? '…'}'),
              Text('Permission: ${_permission?.name ?? '…'}'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: _requestPermission,
                    child: const Text('Request permission'),
                  ),
                  OutlinedButton(
                    onPressed: _openSettings,
                    child: const Text('Open settings'),
                  ),
                ],
              ),
            ],
          ),
          _Section(
            title: 'Settings',
            children: [
              const Text('Interval (Android only)'),
              const SizedBox(height: 4),
              SegmentedButton<Duration>(
                segments: [
                  for (final interval in _intervals)
                    ButtonSegment(
                      value: interval,
                      label: Text('${interval.inSeconds}s'),
                    ),
                ],
                selected: {_interval},
                onSelectionChanged: (value) =>
                    _configure(interval: value.single),
              ),
              const SizedBox(height: 12),
              const Text('Minimum confidence'),
              const SizedBox(height: 4),
              SegmentedButton<ActivityConfidence>(
                segments: [
                  for (final confidence in ActivityConfidence.values)
                    ButtonSegment(
                      value: confidence,
                      label: Text(confidence.name),
                    ),
                ],
                selected: {_minConfidence},
                onSelectionChanged: (value) =>
                    _configure(minConfidence: value.single),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: listening ? _stop : _start,
            icon: Icon(listening ? Icons.stop : Icons.play_arrow),
            label: Text(listening ? 'Stop' : 'Start'),
          ),
          if (_lastError != null) ...[
            const SizedBox(height: 12),
            Text(
              _describeError(_lastError!),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Events (${_events.length})',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: _events.isEmpty
                    ? null
                    : () => setState(_events.clear),
                child: const Text('Clear'),
              ),
            ],
          ),
          if (_events.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text('No events yet.', textAlign: TextAlign.center),
            ),
          for (final event in _events)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(_iconFor(event.type)),
              title: Text(event.type.name),
              subtitle: Text(event.confidence.name),
              trailing: Text(_formatTime(event.timestamp)),
            ),
        ],
      ),
    );
  }

  static String _describeError(Object error) {
    if (error is ActivityRecognitionException) {
      final message = error.message;
      return message == null ? error.code.name : '${error.code.name}: $message';
    }
    return error.toString();
  }

  static IconData _iconFor(ActivityType type) => switch (type) {
    ActivityType.inVehicle => Icons.directions_car,
    ActivityType.onBicycle => Icons.directions_bike,
    ActivityType.running => Icons.directions_run,
    ActivityType.walking => Icons.directions_walk,
    ActivityType.still => Icons.accessibility_new,
    ActivityType.unknown => Icons.help_outline,
  };

  static String _formatTime(DateTime timestamp) {
    final local = timestamp.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.trailing});

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                ?trailing,
              ],
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}
