// Voice recognition wrapper used by the mock interview flow.
//
// Uses the `speech_to_text` package which provides a single API that works on
// web (Web Speech API), Android (native SpeechRecognizer) and other
// platforms, so we do not need any direct JS interop or conditional imports.

import 'dart:async';

import 'package:speech_to_text/speech_to_text.dart' as stt;

abstract class SpeechController {
  bool get isSupported;
  Stream<String> get transcriptStream;
  Stream<bool> get listeningStream;
  Future<bool> start({String languageCode = 'en-US'});
  Future<void> stop();
  void dispose();
}

SpeechController createSpeechController() => _SpeechToTextController();

class _SpeechToTextController implements SpeechController {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final _transcript = StreamController<String>.broadcast();
  final _listening = StreamController<bool>.broadcast();

  bool _initialized = false;
  bool _available = false;

  Future<void> _init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      _available = await _speech.initialize(
        onStatus: (status) {
          final listening = status == stt.SpeechToText.listeningStatus;
          _listening.add(listening);
        },
        onError: (_) {
          _listening.add(false);
        },
      );
    } catch (_) {
      _available = false;
    }
  }

  @override
  bool get isSupported => _available || !_initialized;

  @override
  Stream<String> get transcriptStream => _transcript.stream;

  @override
  Stream<bool> get listeningStream => _listening.stream;

  @override
  Future<bool> start({String languageCode = 'en-US'}) async {
    await _init();
    if (!_available) return false;
    try {
      await _speech.listen(
        localeId: languageCode,
        listenOptions: stt.SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: stt.ListenMode.dictation,
        ),
        onResult: (result) {
          if (result.finalResult) {
            final text = result.recognizedWords.trim();
            if (text.isNotEmpty) _transcript.add(text);
          }
        },
      );
      _listening.add(true);
      return true;
    } catch (_) {
      _listening.add(false);
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _speech.stop();
    } catch (_) {}
    _listening.add(false);
  }

  @override
  void dispose() {
    try {
      _speech.cancel();
    } catch (_) {}
    _transcript.close();
    _listening.close();
  }
}
