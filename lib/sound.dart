import 'dart:async';

import 'package:flutter/foundation.dart';

import 'native_sound_player.dart'
    if (dart.library.js_interop) 'web_sound_player.dart';
import 'sound_player.dart';

export 'native_sound_player.dart'
    if (dart.library.js_interop) 'web_sound_player.dart'
    show audioCanStart, prepareOpeningAudio, unlockAudio;

abstract interface class ShopSound {
  void setPlaying(bool enabled);
  Future<void> speak(String asset, {bool word = false});
  void effect(String name);
  void dispose();
}

class _Speech {
  _Speech(this.asset, this.word);

  final String asset;
  final bool word;
  final done = Completer<void>();
}

class ShopAudio implements ShopSound {
  final _music = createPlayer(ShopTrack.music);
  final _voice = createPlayer(ShopTrack.voice);
  final _effects = <String, ShopPlayer>{};
  final _effectRequests = <String, int>{};
  StreamSubscription<void>? _completion;
  _Speech? _requestedSpeech;
  _Speech? _playingSpeech;
  String? _nextWord;
  Future<void> _queue = Future.value();
  bool _musicLoaded = false;
  bool _enabled = false;
  bool _closed = false;

  static const musicLevel = 0.24;
  static const duckedLevel = 0.07;

  void _enqueue(Future<void> Function() action) {
    _queue = _queue.then((_) async {
      try {
        if (!_closed) await action();
      } catch (error) {
        debugPrint('Shop audio: $error');
      }
    });
  }

  void _finishSpeech(_Speech speech) {
    if (_requestedSpeech != speech) return;
    _requestedSpeech = null;
    speech.done.complete();
    final word = _nextWord;
    _nextWord = null;
    if (word != null) {
      unawaited(speak(word, word: true));
    } else {
      _enqueue(() async {
        if (_requestedSpeech == null) await _music.setVolume(musicLevel);
      });
    }
  }

  void _cancelSpeech() {
    _requestedSpeech?.done.complete();
    _requestedSpeech = null;
    _nextWord = null;
  }

  @override
  void setPlaying(bool enabled) {
    _enabled = enabled;
    if (!enabled) _cancelSpeech();
    _enqueue(() async {
      if (!enabled) {
        _playingSpeech = null;
        await _voice.stop();
        for (final effect in _effects.values) {
          await effect.stop();
        }
        if (_musicLoaded) await _music.pause();
        return;
      }
      if (!_musicLoaded) {
        await _music.configure();
        await _voice.configure();
        _completion ??= _voice.onPlayerComplete.listen((_) {
          final speech = _playingSpeech;
          _playingSpeech = null;
          if (speech != null) _finishSpeech(speech);
        });
        await _music.setLoop();
        await _music.setSource('sounds/music/shop.m4a');
        _musicLoaded = true;
      }
      if (!_enabled) return;
      await _music.setVolume(
        _requestedSpeech == null ? musicLevel : duckedLevel,
      );
      await _music.resume();
    });
  }

  @override
  Future<void> speak(String asset, {bool word = false}) {
    if (!_enabled || _closed) return Future.value();
    final current = _requestedSpeech;
    if (current?.asset == asset) return current!.done.future;
    if (word && current != null && !current.word) {
      _nextWord = asset;
      return Future.value();
    }
    _cancelSpeech();
    final request = _Speech(asset, word);
    _requestedSpeech = request;
    _enqueue(() async {
      try {
        if (_requestedSpeech != request || !_enabled) return;
        _playingSpeech = null;
        await _voice.stop();
        await _music.setVolume(duckedLevel);
        if (_requestedSpeech != request || !_enabled) return;
        await _voice.setSource(request.asset);
        if (_requestedSpeech != request || !_enabled || _closed) return;
        _playingSpeech = request;
        await _voice.resume();
      } catch (_) {
        if (_playingSpeech == request) _playingSpeech = null;
        _finishSpeech(request);
        rethrow;
      }
    });
    return request.done.future;
  }

  @override
  void effect(String name) {
    if (!_enabled || _closed) return;
    final request = (_effectRequests[name] ?? 0) + 1;
    _effectRequests[name] = request;
    _enqueue(() async {
      if (!_enabled || _effectRequests[name] != request) return;
      var player = _effects[name];
      if (player == null) {
        player = createPlayer(ShopTrack.effect);
        _effects[name] = player;
        await player.configure();
        await player.setVolume(0.36);
      } else {
        await player.stop();
      }
      if (_enabled && _effectRequests[name] == request) {
        await player.setSource('sounds/effects/$name.m4a');
        if (_enabled && !_closed && _effectRequests[name] == request) {
          await player.resume();
        }
      }
    });
  }

  @override
  void dispose() {
    _closed = true;
    _cancelSpeech();
    unawaited(_completion?.cancel());
    unawaited(
      _queue.whenComplete(() async {
        await _voice.dispose();
        await _music.dispose();
        for (final effect in _effects.values) {
          await effect.dispose();
        }
      }),
    );
  }
}
