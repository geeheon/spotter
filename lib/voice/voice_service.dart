import 'package:speech_to_text/speech_to_text.dart';

/// Thin wrapper over speech_to_text for push-to-talk set logging. No audio is
/// recorded or stored — transcription happens on-device via Android's
/// SpeechRecognizer.
class VoiceService {
  final SpeechToText _stt = SpeechToText();
  bool _inited = false;
  void Function(String status)? _onStatus;
  void Function(String error)? _onError;

  bool get isAvailable => _stt.isAvailable;
  bool get isListening => _stt.isListening;

  Future<bool> init() async {
    if (_inited) return _stt.isAvailable;
    _inited = await _stt.initialize(
      onStatus: (s) => _onStatus?.call(s),
      onError: (e) => _onError?.call(e.errorMsg),
    );
    return _inited;
  }

  Future<void> start({
    required void Function(String text, bool isFinal) onResult,
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    _onStatus = onStatus;
    _onError = onError;
    await _stt.listen(
      onResult: (r) => onResult(r.recognizedWords, r.finalResult),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
        listenFor: const Duration(seconds: 12),
        pauseFor: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> stop() => _stt.stop();
  Future<void> cancel() => _stt.cancel();
}
