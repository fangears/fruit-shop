import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

import 'sound_player.dart';

// All playback uses the context unlocked by the same user gesture.
web.AudioContext? _context;

Future<void> unlockAudio() async {
  final context = _context ??= web.AudioContext();
  if (context.state != 'running') {
    await context.resume().toDart.timeout(const Duration(seconds: 2));
  }
}

ShopPlayer createPlayer() => _WebPlayer();

class _WebPlayer implements ShopPlayer {
  final _completion = StreamController<void>.broadcast();
  web.AudioBuffer? _buffer;
  web.AudioBufferSourceNode? _source;
  web.GainNode? _gain;
  String? _asset;
  bool _loop = false;
  double _volume = 1;
  double _offset = 0;
  double _startedAt = 0;

  @override
  Stream<void> get onPlayerComplete => _completion.stream;

  @override
  Future<void> configure() async {}

  @override
  Future<void> setLoop() async => _loop = true;

  @override
  Future<void> setSource(String asset) async {
    if (_asset == asset) return;
    final bytes = await rootBundle.load('assets/$asset');
    final data = Uint8List.fromList(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    ).buffer.toJS;
    _buffer = await _context!.decodeAudioData(data).toDart;
    _asset = asset;
    _offset = 0;
  }

  @override
  Future<void> setVolume(double value) async {
    _volume = value;
    _gain?.gain.value = value;
  }

  @override
  Future<void> resume() async {
    if (_source != null) return;
    final context = _context!;
    if (context.state != 'running') {
      // Browsers can suspend a context when the tab or app is backgrounded.
      await unlockAudio();
    }
    final gain = _gain ??= context.createGain()..connect(context.destination);
    gain.gain.value = _volume;
    final source = context.createBufferSource()
      ..buffer = _buffer
      ..loop = _loop
      ..connect(gain);
    source.onended = ((web.Event _) {
      if (_source != source) return;
      _source = null;
      _offset = 0;
      source.disconnect();
      _completion.add(null);
    }).toJS;
    _startedAt = context.currentTime;
    source.start(0, _offset);
    _source = source;
  }

  void _stopSource() {
    final source = _source;
    if (source == null) return;
    _source = null;
    source.onended = null;
    source.stop();
    source.disconnect();
  }

  @override
  Future<void> pause() async {
    if (_source == null) return;
    _offset =
        (_offset + _context!.currentTime - _startedAt) % _buffer!.duration;
    _stopSource();
  }

  @override
  Future<void> stop() async {
    _stopSource();
    _offset = 0;
  }

  @override
  Future<void> dispose() async {
    _stopSource();
    _gain?.disconnect();
    await _completion.close();
  }
}
