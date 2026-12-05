abstract interface class BalanceStore {
  Future<int> read();
  Future<int> apply(int delta);
}
