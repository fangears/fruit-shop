import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'pet_lane.dart';

class PetRunners extends StatefulWidget {
  const PetRunners({
    super.key,
    required this.width,
    required this.floor,
    required this.size,
    required this.active,
    required this.dragging,
    required this.onEffect,
  });

  final double width;
  final double floor;
  final double size;
  final bool active;
  final bool dragging;
  final ValueChanged<String> onEffect;

  @override
  State<PetRunners> createState() => _PetRunnersState();
}

class _PetRunnersState extends State<PetRunners>
    with SingleTickerProviderStateMixin {
  final _lane = PetLane();
  late final Ticker _clock = createTicker(_tick);
  Duration _previous = Duration.zero;

  double get _span => widget.size / math.max(1, widget.width);

  void _tick(Duration time) {
    final elapsed = (time - _previous).inMicroseconds / 1000000;
    _previous = time;
    final visible = _lane.pets.isNotEmpty;
    _lane.advance(elapsed.clamp(0, .05), _span);
    if (visible || _lane.pets.isNotEmpty) setState(() {});
  }

  void _syncClock() {
    if (widget.active && !_clock.isActive) {
      _previous = Duration.zero;
      _clock.start();
    } else if (!widget.active && _clock.isActive) {
      _clock.stop();
    }
  }

  @override
  void initState() {
    super.initState();
    _syncClock();
  }

  @override
  void didUpdateWidget(PetRunners oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncClock();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const names = ['小兔子', '小狗', '小猫'];
    return IgnorePointer(
      ignoring: widget.dragging || !widget.active,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final pet in _lane.pets)
            Positioned(
              key: ValueKey(pet.kind),
              left: widget.width * pet.x - widget.size / 2,
              top: widget.floor - widget.size,
              width: widget.size,
              height: widget.size,
              child: Semantics(
                button: true,
                label: names[pet.kind.index],
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (_lane.tap(pet, _span)) {
                      setState(() {});
                      widget.onEffect(pet.kind.name);
                    }
                  },
                  child: Transform.flip(
                    flipX: pet.direction < 0,
                    child: Image.asset(
                      'assets/pets/${pet.kind.name}${(_lane.time * 11).floor() % 2}.webp',
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
