import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'background_mic_task.dart'; // Import your new task handler

void main() {
  FlutterForegroundTask.initCommunicationPort(); // Initialize port for isolated communication
  runApp(const MicApp());
}

class MicApp extends StatelessWidget {
  const MicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: MicBroadcaster());
  }
}

class MicBroadcaster extends StatefulWidget {
  const MicBroadcaster({super.key});

  @override
  State<MicBroadcaster> createState() => _MicBroadcasterState();
}

class _MicBroadcasterState extends State<MicBroadcaster> {
  final TextEditingController _ipController = TextEditingController(text: "192.168.");
  bool _isStreaming = false;

  @override
  void initState() {
    super.initState();
    _initForegroundTask();
  }

  void _initForegroundTask() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'mic_service',
        channelName: 'Microphone Streamer',
        channelDescription: 'Keeps the mic running when screen is off.',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
        // Removed iconData to safely default to the app's standard icon
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        // The new v6.x syntax replacing interval and isOnceEvent
        eventAction: ForegroundTaskEventAction.repeat(5000), 
        allowWakeLock: true, 
        allowWifiLock: true, 
      ),
    );
  }

  Future<void> _startStreaming() async {
    // Request notification and mic permissions
    await Permission.notification.request();
    var micStatus = await Permission.microphone.request();
    
    if (micStatus != PermissionStatus.granted) return;

    final targetIp = _ipController.text.trim();
    
    // Pass the IP to the background isolate
    await FlutterForegroundTask.saveData(key: 'ipAddress', value: targetIp);

    // Launch the background service
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.restartService();
    } else {
      await FlutterForegroundTask.startService(
        notificationTitle: 'Mic Broadcaster Active',
        notificationText: 'Streaming audio to $targetIp',
        callback: startCallback,
      );
    }

    setState(() => _isStreaming = true);
  }

  Future<void> _stopStreaming() async {
    // Kill the background service entirely
    await FlutterForegroundTask.stopService();
    setState(() => _isStreaming = false);
  }

  @override
  void dispose() {
    _ipController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WithForegroundTask(
      child: Scaffold(
        appBar: AppBar(title: const Text("Wireless Mic Broadcaster")),
        body: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextField(
                controller: _ipController,
                decoration: const InputDecoration(
                  labelText: "PC IP Address",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.wifi),
                ),
                keyboardType: TextInputType.number,
                enabled: !_isStreaming,
              ),
              const SizedBox(height: 40),
              Icon(
                _isStreaming ? Icons.mic : Icons.mic_off,
                size: 100,
                color: _isStreaming ? Colors.green : Colors.red,
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: _isStreaming ? _stopStreaming : _startStreaming,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
                ),
                child: Text(
                  _isStreaming ? "Stop Streaming" : "Start Streaming",
                  style: const TextStyle(fontSize: 20),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}