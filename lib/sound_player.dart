enum ShopTrack { music, voice, effect }

abstract interface class ShopPlayer {
  Stream<void> get onPlayerComplete;
  Future<void> configure();
  Future<void> setLoop();
  Future<void> setSource(String asset);
  Future<void> setVolume(double value);
  Future<void> resume();
  Future<void> pause();
  Future<void> stop();
  Future<void> dispose();
}
