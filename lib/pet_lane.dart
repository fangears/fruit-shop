import 'dart:math';

enum PetKind { rabbit, dog, cat }

class RunnerPet {
  RunnerPet(this.kind, this.x, this.direction);
  final PetKind kind;
  double x;
  int direction;
  bool turning = false;
  double nextTap = 0;
}

class PetLane {
  PetLane({Random? random}) : _random = random ?? Random();

  final Random _random;
  final pets = <RunnerPet>[];
  static const speed = .195;
  double time = 0;
  double _nextEntry = 2.2;

  bool _room(RunnerPet runner, int direction, double span) => !pets.any(
    (other) =>
        other != runner &&
        other.direction == direction &&
        (runner.x - other.x).abs() < span * 1.04,
  );

  bool tap(RunnerPet pet, double span) {
    if (!pets.contains(pet) || time < pet.nextTap) return false;
    pet.nextTap = time + 1;
    if (_room(pet, -pet.direction, span)) {
      pet.direction = -pet.direction;
      pet.turning = false;
    } else {
      pet.turning = true;
    }
    return true;
  }

  void advance(double elapsed, double span) {
    time += elapsed;
    for (final pet in pets) {
      if (pet.turning && _room(pet, -pet.direction, span)) {
        pet.direction = -pet.direction;
        pet.turning = false;
      }
      pet.x += speed * pet.direction * elapsed;
      if (pet.turning) pet.x = pet.x.clamp(span / 2, 1 - span / 2);
    }

    // Re-space travel after a viewport change or when a runner has to wait at an edge.
    for (final direction in [-1, 1]) {
      final sameDirection =
          pets.where((pet) => pet.direction == direction).toList()
            ..sort((a, b) => (direction * b.x).compareTo(direction * a.x));
      for (var i = 1; i < sameDirection.length; i++) {
        final preceding = sameDirection[i - 1];
        final pet = sameDirection[i];
        final limit = preceding.x - direction * span * 1.04;
        pet.x = direction == 1 ? min(pet.x, limit) : max(pet.x, limit);
      }
    }
    pets.removeWhere(
      (pet) => pet.direction == 1 ? pet.x > 1 + span / 2 : pet.x < -span / 2,
    );
    if (time < _nextEntry) return;
    final available = PetKind.values
        .where((kind) => !pets.any((pet) => pet.kind == kind))
        .toList();
    if (available.isEmpty) return;
    final kind = available[_random.nextInt(available.length)];
    final first = _random.nextBool() ? 1 : -1;
    for (final direction in [first, -first]) {
      final next = RunnerPet(
        kind,
        direction == 1 ? -span / 2 : 1 + span / 2,
        direction,
      );
      if (_room(next, direction, span)) {
        pets.add(next);
        _nextEntry = time + 2.45;
        return;
      }
    }
    _nextEntry = time + .30;
  }
}
