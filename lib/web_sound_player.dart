import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

import 'sound_player.dart';

web.AudioContext? _context;
final _openingAudio = <String, Future<ByteData?>>{};

bool audioCanStart() {
  try {
    return (_context ??= web.AudioContext()).state == 'running';
  } catch (_) {
    return false;
  }
}

void prepareOpeningAudio(String order) {
  for (final asset in ['sounds/music/shop.m4a', order]) {
    _openingAudio.putIfAbsent(asset, () async {
      try {
        return await _loadAudio(asset);
      } catch (error) {
        // Opening the shop does not depend on the audio request succeeding.
        return null;
      }
    });
  }
}

Future<ByteData> _loadAudio(String asset) =>
    rootBundle.load('assets/$asset').timeout(const Duration(seconds: 12));

Future<void> unlockAudio() async {
  final context = _context ??= web.AudioContext();
  if (context.state != 'running') {
    await context.resume().toDart.timeout(const Duration(seconds: 2));
  }
}

ShopPlayer createPlayer(ShopTrack track) => _WebPlayer(track);

class _WebPlayer implements ShopPlayer {
  _WebPlayer(this._track) : _volume = _track == ShopTrack.voice ? .65 : 1;

  final ShopTrack _track;
  final _completion = StreamController<void>.broadcast();
  web.AudioBuffer? _buffer;
  web.AudioBufferSourceNode? _source;
  web.GainNode? _gain;
  web.GainNode? _fade;
  String? _asset;
  bool _loop = false;
  double _volume;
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
    final bytes = await _openingAudio.remove(asset) ?? await _loadAudio(asset);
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
    final volume = _gain?.gain;
    if (volume != null && _source != null) {
      final now = _context!.currentTime;
      volume.cancelScheduledValues(now);
      volume.setTargetAtTime(value, now, .06);
    }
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
    final fade = _fade ??= context.createGain()..connect(gain);
    final now = context.currentTime;
    gain.gain.cancelScheduledValues(now);
    gain.gain.setValueAtTime(_volume, now);
    fade.gain.cancelScheduledValues(now);
    fade.gain.setValueAtTime(0, now);
    final fadeIn = switch (_track) {
      ShopTrack.music => 1.2,
      ShopTrack.voice => .08,
      ShopTrack.effect => .05,
    };
    fade.gain.linearRampToValueAtTime(1, now + fadeIn);
    final source = context.createBufferSource()
      ..buffer = _buffer
      ..loop = _loop
      ..connect(fade);
    source.onended = ((web.Event _) {
      if (_source != source) return;
      _source = null;
      _offset = 0;
      source.disconnect();
      _completion.add(null);
    }).toJS;
    _startedAt = now;
    source.start(now, _offset);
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
    _fade?.disconnect();
    _gain?.disconnect();
    await _completion.close();
  }
}
