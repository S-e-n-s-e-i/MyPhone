import 'dart:io';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:record/record.dart';

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(MicTaskHandler());
}

class MicTaskHandler extends TaskHandler {
  final AudioRecorder _audioRecorder = AudioRecorder();
  Socket? _socket;

  @override
  // 1. Updated signature: Changed 'SendPort?' to 'TaskStarter'
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    final targetIp = await FlutterForegroundTask.getData<String>(key: 'ipAddress');
    if (targetIp == null) return;

    try {
      _socket = await Socket.connect(targetIp, 5000);
      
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
        onError: (error) => FlutterForegroundTask.stopService(),
      );
    } catch (e) {
      FlutterForegroundTask.stopService();
    }
  }

  @override
  // 2. Updated signature: Changed 'SendPort?' to 'bool'
  Future<void> onDestroy(DateTime timestamp, bool isForce) async {
    await _audioRecorder.stop();
    _audioRecorder.dispose();
    _socket?.destroy();
    _socket = null;
  }

  @override
  // 3. Updated signature: Removed the second parameter entirely
  void onRepeatEvent(DateTime timestamp) {
    // Required override, but we leave it empty
  }
}