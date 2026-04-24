import 'dart:io';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(const MicApp());
}

class MicApp extends StatelessWidget {
  const MicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: MicBroadcaster(),
    );
  }
}

class MicBroadcaster extends StatefulWidget {
  const MicBroadcaster({super.key});

  @override
  State<MicBroadcaster> createState() => _MicBroadcasterState();
}

class _MicBroadcasterState extends State<MicBroadcaster> {
  final AudioRecorder _audioRecorder = AudioRecorder();
  Socket? _socket;
  bool _isStreaming = false;
  
  // 1. Add a controller to read what you type
  final TextEditingController _ipController = TextEditingController(text: "192.168."); 

  Future<void> _startStreaming() async {
    var status = await Permission.microphone.request();
    if (status != PermissionStatus.granted) {
      debugPrint('Microphone permission denied');
      return;
    }

    try {
      // 2. Use the text typed into the UI instead of a hardcoded string
      final targetIp = _ipController.text.trim();
      
      _socket = await Socket.connect(targetIp, 5000);
      debugPrint('Connected to PC Server at $targetIp');

      setState(() {
        _isStreaming = true;
      });

      final recordStream = await _audioRecorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 44100,
        numChannels: 1,
      ));

      recordStream.listen(
        (data) {
          if (_socket != null) {
            _socket!.add(data);
          }
        },
        onDone: () => _stopStreaming(),
        onError: (error) => debugPrint('Mic stream error: $error'),
      );

    } catch (e) {
      debugPrint('Error connecting to socket: $e');
      // Show a visual error if connection fails (e.g., wrong IP or blocked by firewall)
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Connection failed: Check IP and PC Firewall')),
        );
      }
      _stopStreaming();
    }
  }

  Future<void> _stopStreaming() async {
    await _audioRecorder.stop();
    _socket?.destroy();
    _socket = null;
    
    if (mounted) {
      setState(() {
        _isStreaming = false;
      });
    }
  }

  @override
  void dispose() {
    _audioRecorder.dispose();
    _socket?.destroy();
    _ipController.dispose(); // Clean up the controller
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Wireless Mic Broadcaster")),
      body: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 3. Add the UI Input Field
            TextField(
              controller: _ipController,
              decoration: const InputDecoration(
                labelText: "PC IP Address",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.wifi),
              ),
              keyboardType: TextInputType.number,
              enabled: !_isStreaming, // Disable editing while streaming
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
    );
  }
}