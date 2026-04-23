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

  Future<void> _startStreaming() async {
    // 1. Request Microphone Permission
    var status = await Permission.microphone.request();
    if (status != PermissionStatus.granted) {
      debugPrint('Microphone permission denied');
      return;
    }

    try {
      // 2. Connect to the PC Server
      // We connect to 127.0.0.1 because ADB reverse will route this to the PC
      _socket = await Socket.connect('127.0.0.1', 5000);
      debugPrint('Connected to PC Server');

      setState(() {
        _isStreaming = true;
      });

      // 3. Start the Audio Stream
      // The parameters MUST match what PyAudio is expecting on the PC!
      final recordStream = await _audioRecorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits, // Raw 16-bit PCM
        sampleRate: 44100,               // 44.1 kHz
        numChannels: 1,                  // Mono
      ));

      // 4. The Pipe: Listen to the mic stream and shove bytes into the socket
      recordStream.listen(
        (data) {
          if (_socket != null) {
            _socket!.add(data); // Send the raw bytes over TCP
          }
        },
        onDone: () => _stopStreaming(),
        onError: (error) => debugPrint('Mic stream error: $error'),
      );

    } catch (e) {
      debugPrint('Error connecting to socket: $e');
      _stopStreaming();
    }
  }

  Future<void> _stopStreaming() async {
    // 5. Clean up hardware and network resources
    await _audioRecorder.stop();
    _socket?.destroy();
    _socket = null;
    
    if (mounted) {
      setState(() {
        _isStreaming = false;
      });
    }
    debugPrint('Disconnected and stopped streaming');
  }

  @override
  void dispose() {
    _audioRecorder.dispose();
    _socket?.destroy();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("PC Mic Broadcaster")),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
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