import 'package:audioplayers/audioplayers.dart';

import 'sound_player.dart';

Future<void> unlockAudio() async {}

bool audioCanStart() => true;

void prepareOpeningAudio(String order) {}

ShopPlayer createPlayer(ShopTrack track) => _NativePlayer();

class _NativePlayer implements ShopPlayer {
  final _player = AudioPlayer();

  @override
  Stream<void> get onPlayerComplete => _player.onPlayerComplete;

  @override
  Future<void> configure() => _player.setAudioContext(
    AudioContext(
      android: const AudioContextAndroid(audioFocus: AndroidAudioFocus.none),
      iOS: AudioContextIOS(
        options: const {AVAudioSessionOptions.mixWithOthers},
      ),
    ),
  );

  @override
  Future<void> setLoop() => _player.setReleaseMode(ReleaseMode.loop);

  @override
  Future<void> setSource(String asset) => _player.setSource(AssetSource(asset));

  @override
  Future<void> setVolume(double value) => _player.setVolume(value);

  @override
  Future<void> resume() => _player.resume();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}
