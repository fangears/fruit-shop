import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'game.dart';
import 'pet_runners.dart';
import 'style.dart';

class Delivery {
  const Delivery(this.fruit, this.sequence);

  final Fruit fruit;
  final int sequence;
}

class ShopScene extends StatefulWidget {
  const ShopScene({
    super.key,
    required this.game,
    required this.active,
    required this.onPronounce,
    required this.onRepeat,
    required this.onDrop,
    required this.onEffect,
  });

  final ShopGame game;
  final bool active;
  final ValueChanged<Fruit> onPronounce;
  final VoidCallback onRepeat;
  final ValueChanged<Delivery> onDrop;
  final ValueChanged<String> onEffect;

  @override
  State<ShopScene> createState() => _ShopSceneState();
}

class _ShopSceneState extends State<ShopScene> with TickerProviderStateMixin {
  late final AnimationController _wind = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  );
  Timer? _poseTimer;
  late int _sequence;
  int _pose = 0;
  bool _dragging = false;
  bool _reduceMotion = false;

  ShopGame get _game => widget.game;

  @override
  void initState() {
    super.initState();
    _sequence = _game.order.sequence;
    _poseTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (widget.active && !_reduceMotion && _game.waiting && !_dragging) {
        setState(() => _pose = 1 - _pose);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncWind();
  }

  @override
  void didUpdateWidget(ShopScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_sequence != _game.order.sequence) {
      _sequence = _game.order.sequence;
      _pose = 0;
      _dragging = false;
    }
    if (oldWidget.active != widget.active) _syncWind();
  }

  void _syncWind() {
    if (!_reduceMotion && widget.active) {
      if (!_wind.isAnimating) _wind.repeat();
    } else {
      _wind.stop();
    }
  }

  void _drag(bool dragging) {
    if (mounted && dragging != _dragging) setState(() => _dragging = dragging);
  }

  @override
  void dispose() {
    _poseTimer?.cancel();
    _wind.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, limits) {
        final size = limits.biggest;
        final w = size.width;
        final h = size.height;
        final wide = w >= h;
        final shelf = Rect.fromLTWH(
          math.max(insets.left + 12, w * (wide ? .055 : .045)),
          math.max(insets.top + 57, h * (wide ? .129 : .128)),
          w * (wide ? .56 : .91),
          h * (wide ? .66 : .438),
        );
        final floor = h * (wide ? .825 : .87);
        final petFloor = floor + h * .012;
        final petSize = math.min(w * .13, h * .105);
        final tableTop = petFloor + h * .014;
        final register = Rect.fromLTWH(
          math.max(16, w * (wide ? .085 : .095)),
          math.min(
                tableTop + (h - tableTop) * .73,
                h - insets.bottom - h * .012,
              ) -
              h * (wide ? .205 : .169),
          math.min(w * (wide ? .21 : .34), h * .32),
          h * (wide ? .205 : .169),
        );
        final customerHeight = h * (wide ? .445 : .298);
        final customerWidth = math.min(
          w * (wide ? .25 : .40),
          customerHeight * .92,
        );
        final customer = Rect.fromLTWH(
          w * (wide ? .79 : .756) - customerWidth / 2,
          floor - customerHeight,
          customerWidth,
          customerHeight,
        );
        final bubbleWidth = wide ? w * .285 : w * .51;
        final boxLeft = wide
            ? math.min(
                customer.center.dx - bubbleWidth / 2,
                w - insets.right - bubbleWidth - 12,
              )
            : math.max(insets.left + 12, w * .052);
        final bubbleTop = wide
            ? math.max(insets.top + 58, customer.top - h * .168)
            : customer.top + h * .025;
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.hardEdge,
          children: [
            const Image(
              image: AssetImage('assets/scene/room.webp'),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
            Positioned(
              top: -h * .05,
              left: -w * .03,
              width: w * (wide ? .31 : .51),
              height: h * (wide ? .205 : .16),
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _wind,
                  builder: (context, child) => Transform.rotate(
                    angle: _reduceMotion
                        ? 0
                        : math.sin(_wind.value * math.pi * 2) * .032,
                    alignment: Alignment.topLeft,
                    child: child,
                  ),
                  child: const Image(
                    image: AssetImage('assets/scene/leaves.webp'),
                    fit: BoxFit.fill,
                  ),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: shelf,
              child: const Image(
                image: AssetImage('assets/scene/shelf.webp'),
                fit: BoxFit.fill,
                excludeFromSemantics: true,
              ),
            ),
            for (var slot = 0; slot < _game.shelf.length; slot++)
              if (!((_game.phase == ShopPhase.sold ||
                      _game.phase == ShopPhase.leaving) &&
                  _game.shelf[slot] == _game.order.fruit))
                _shelfFruit(shelf, slot),
            if (_game.phase != ShopPhase.refilling)
              Positioned.fromRect(rect: customer, child: _customer()),
            if (_game.waiting && widget.active)
              Positioned.fromRect(
                rect: Rect.fromLTRB(
                  customer.left,
                  customer.top,
                  customer.right,
                  math.min(customer.bottom, petFloor - petSize),
                ),
                child: Semantics(
                  button: true,
                  label: '顾客，点按重听订单',
                  child: GestureDetector(
                    key: const ValueKey('customer-repeat'),
                    behavior: HitTestBehavior.translucent,
                    onTap: widget.onRepeat,
                  ),
                ),
              ),
            if (!_reduceMotion)
              Positioned.fill(
                child: PetRunners(
                  width: w,
                  floor: petFloor,
                  size: petSize,
                  active: widget.active,
                  dragging: _dragging,
                  onEffect: widget.onEffect,
                ),
              ),
            Positioned(
              top: tableTop,
              left: 0,
              right: 0,
              bottom: 0,
              child: const IgnorePointer(
                child: DecoratedBox(
                  key: ValueKey('tabletop'),
                  decoration: BoxDecoration(
                    color: Color(0xFFF0B15F),
                    boxShadow: [
                      BoxShadow(color: Color(0x665B311B), blurRadius: 8),
                    ],
                  ),
                  child: Image(
                    image: AssetImage('assets/scene/tabletop.webp'),
                    fit: BoxFit.fill,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
            Positioned(
              left: register.left + register.width * .035,
              top: register.bottom - h * .008,
              width: register.width * .935,
              height: h * .016,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0x60532F1B),
                    borderRadius: BorderRadius.all(Radius.elliptical(160, 12)),
                    boxShadow: [
                      BoxShadow(color: Color(0x66532F1B), blurRadius: 8),
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fromRect(
              key: const ValueKey('cash-register'),
              rect: register,
              child: _Register(
                balance: _game.balance,
                delta: _game.balanceChange,
                onTap: () => widget.onEffect('register'),
              ),
            ),
            if (_game.waiting ||
                _game.phase == ShopPhase.saving ||
                _game.reaction != null)
              Positioned(
                left: boxLeft,
                top: bubbleTop,
                width: bubbleWidth,
                child: IgnorePointer(
                  child: Align(
                    alignment: wide ? Alignment.topCenter : Alignment.topRight,
                    child: _OrderBubble(
                      key: ValueKey((_game.order.sequence, _game.reaction)),
                      order: _game.order,
                      reaction: _game.reaction,
                      portrait: !wide,
                      reduceMotion: _reduceMotion,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _shelfFruit(Rect shelf, int slot) {
    final fruit = _game.shelf[slot];
    final width = shelf.width * .264;
    final height = shelf.height * .34;
    final center = shelf.left + shelf.width * ([.212, .503, .791][slot % 3]);
    final foot = shelf.top + shelf.height * (slot < 3 ? .475 : .866);
    if (_game.refillSlot == slot && !_reduceMotion) {
      return Positioned(
        key: const ValueKey('fruit-refill'),
        left: center - width / 2,
        top: foot - height,
        width: width,
        height: height,
        child: IgnorePointer(
          child: TweenAnimationBuilder<double>(
            key: ValueKey(fruit),
            tween: Tween(begin: 0, end: 1),
            duration: ShopTiming.refill,
            curve: Curves.bounceOut,
            builder: (context, value, child) => FractionalTranslation(
              translation: Offset(0, -1.6 * (1 - value)),
              child: child,
            ),
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: width * .90,
                height: height - 24,
                child: Image.asset(
                  fruit.image,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Positioned(
      left: center - width / 2,
      top: foot - height,
      width: width,
      height: height,
      child: Draggable<Delivery>(
        key: ValueKey('drag-${fruit.name}'),
        data: Delivery(fruit, _game.order.sequence),
        maxSimultaneousDrags: _game.waiting && !_dragging ? 1 : 0,
        rootOverlay: true,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        onDragStarted: () => _drag(true),
        onDragEnd: (_) => _drag(false),
        feedback: Transform.translate(
          offset: Offset(-height * .39, -height * .63),
          child: SizedBox(
            width: height * .78,
            height: height * .78,
            child: Image.asset(fruit.image, fit: BoxFit.contain),
          ),
        ),
        childWhenDragging: _FruitLabel(fruit: fruit, visible: false),
        child: Semantics(
          label: '${fruit.chinese} · ${fruit.english}',
          button: true,
          child: GestureDetector(
            key: ValueKey(fruit),
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onPronounce(fruit),
            child: ExcludeSemantics(child: _FruitLabel(fruit: fruit)),
          ),
        ),
      ),
    );
  }

  Widget _customer() => DragTarget<Delivery>(
    key: const ValueKey('customer-drop'),
    onWillAcceptWithDetails: (event) =>
        _game.waiting &&
        event.data.sequence == _game.order.sequence &&
        _game.shelf.contains(event.data.fruit),
    onAcceptWithDetails: (event) => widget.onDrop(event.data),
    builder: (context, candidates, rejected) {
      final phase = _game.phase;
      final customer = _game.order.customer.name;
      final expression = switch (phase) {
        ShopPhase.sold || ShopPhase.leaving => 'happy',
        ShopPhase.rejected => 'sad',
        _ => _pose == 0 ? 'wait1' : 'wait2',
      };
      final duration = _reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 260);
      return IgnorePointer(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(_game.order.sequence),
          tween: Tween(begin: 0, end: 1),
          duration: _reduceMotion ? Duration.zero : ShopTiming.arrival,
          curve: Curves.easeOutCubic,
          builder: (context, arrival, child) {
            return FractionalTranslation(
              translation: Offset((1 - arrival) * .9, 0),
              child: Opacity(opacity: arrival, child: child),
            );
          },
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: phase == ShopPhase.leaving ? 1.0 : 0.0),
            duration: _reduceMotion ? Duration.zero : ShopTiming.departure,
            curve: Curves.easeInCubic,
            builder: (context, exit, child) => FractionalTranslation(
              translation: Offset(exit * 1.15, 0),
              child: Opacity(opacity: 1 - exit, child: child),
            ),
            child: AnimatedScale(
              duration: duration,
              scale: candidates.isNotEmpty ? 1.046 : 1,
              child: Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      widthFactor: .68,
                      heightFactor: .055,
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          shape: BoxShape.rectangle,
                          borderRadius: BorderRadius.all(
                            Radius.elliptical(100, 30),
                          ),
                          gradient: RadialGradient(
                            colors: [Color(0x725B341B), Color(0x005B341B)],
                          ),
                        ),
                      ),
                    ),
                  ),
                  _Performance(
                    phase: phase,
                    reduceMotion: _reduceMotion,
                    child: AnimatedSwitcher(
                      duration: duration,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.bottomCenter,
                        fit: StackFit.expand,
                        children: [...previous, ?current],
                      ),
                      child: AnimatedBuilder(
                        key: ValueKey(expression),
                        animation: _wind,
                        builder: (context, child) => Transform.rotate(
                          alignment: Alignment.bottomCenter,
                          angle: _game.waiting && !_dragging && !_reduceMotion
                              ? math.sin(_wind.value * 2 * math.pi) * .022
                              : 0,
                          child: child,
                        ),
                        child: Transform.flip(
                          flipX: expression == 'wait2',
                          child: Image.asset(
                            'assets/poses/$customer-$expression.webp',
                            fit: BoxFit.contain,
                            alignment: Alignment.bottomCenter,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (phase == ShopPhase.sold || phase == ShopPhase.rejected)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey(phase),
                          tween: Tween(
                            begin: _reduceMotion ? .55 : 0,
                            end: _reduceMotion ? .55 : 1,
                          ),
                          duration: _reduceMotion
                              ? Duration.zero
                              : ShopTiming.reaction,
                          builder: (context, value, child) => CustomPaint(
                            key: ValueKey('feedback-${phase.name}'),
                            painter: _FeedbackPaint(
                              phase == ShopPhase.sold,
                              value,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _FruitLabel extends StatelessWidget {
  const _FruitLabel({required this.fruit, this.visible = true});

  final Fruit fruit;
  final bool visible;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: LayoutBuilder(
          builder: (context, limits) => SizedBox(
            width: limits.maxHeight * 1.18,
            child: visible
                ? Image.asset(
                    fruit.image,
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                  )
                : null,
          ),
        ),
      ),
      const SizedBox(height: 3),
      Container(
        decoration: BoxDecoration(
          color: const Color(0xFFFCEAC0),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFD5AE71)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        child: Text(
          fruit.english,
          maxLines: 1,
          style: fruitDisplay.copyWith(
            fontSize: 16,
            letterSpacing: 0,
            height: 1.25,
          ),
        ),
      ),
    ],
  );
}

class _Performance extends StatelessWidget {
  const _Performance({
    required this.phase,
    required this.reduceMotion,
    required this.child,
  });

  final ShopPhase phase;
  final bool reduceMotion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final success = phase == ShopPhase.sold;
    if (reduceMotion || (!success && phase != ShopPhase.rejected)) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(phase),
      tween: Tween(begin: 0, end: 1),
      duration: ShopTiming.reaction,
      builder: (context, progress, child) {
        if (success) {
          final hop = math.sin(math.pi * (progress / .66).clamp(0, 1));
          return FractionalTranslation(
            translation: Offset(0, -.095 * hop),
            child: child,
          );
        }
        return Transform.rotate(
          angle: math.sin(progress * math.pi * 6) * .055 * (1 - progress),
          alignment: Alignment.bottomCenter,
          child: child,
        );
      },
      child: child,
    );
  }
}

class _Register extends StatefulWidget {
  const _Register({
    required this.balance,
    required this.delta,
    required this.onTap,
  });

  final int balance;
  final int delta;
  final VoidCallback onTap;

  @override
  State<_Register> createState() => _RegisterState();
}

class _RegisterState extends State<_Register>
    with SingleTickerProviderStateMixin {
  static final _bounce = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 0.0,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 19,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: -.58,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 33,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: -.58,
        end: .18,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 28,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: .18,
        end: 0.0,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 20,
    ),
  ]);

  late final AnimationController _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void didUpdateWidget(_Register oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.delta > 0 && oldWidget.delta <= 0) _press.forward(from: 0);
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limits) {
      final w = limits.maxWidth;
      final h = limits.maxHeight;
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      return Semantics(
        button: true,
        label: '收银机',
        child: GestureDetector(
          key: const ValueKey('register-control'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            _press.forward(from: 0);
            widget.onTap();
          },
          child: AnimatedBuilder(
            animation: _press,
            builder: (context, child) {
              if (reduceMotion) return child!;
              final compression = _bounce.evaluate(_press);
              return Transform.scale(
                key: const ValueKey('register-bounce'),
                scaleX: 1 + .08 * compression,
                scaleY: 1 - .13 * compression,
                alignment: const Alignment(0, 1.072),
                transformHitTests: false,
                child: child,
              );
            },
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                const FractionalTranslation(
                  translation: Offset(.614, .036),
                  child: ClipPath(
                    clipper: _RegisterClip(_RegisterPart.foot),
                    child: Image(
                      image: AssetImage('assets/scene/register.webp'),
                      fit: BoxFit.fill,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
                AnimatedBuilder(
                  animation: _press,
                  builder: (context, child) {
                    if (reduceMotion || !_press.isAnimating) return child!;
                    return Stack(
                      fit: StackFit.expand,
                      clipBehavior: Clip.none,
                      children: [
                        ClipPath(
                          clipper: const _RegisterClip(_RegisterPart.housing),
                          child: child,
                        ),
                        Transform.rotate(
                          alignment: const Alignment(.809, .121),
                          angle: -.32 * math.sin(math.pi * _press.value),
                          child: ClipPath(
                            clipper: const _RegisterClip(_RegisterPart.handle),
                            child: child,
                          ),
                        ),
                        ClipPath(
                          clipper: const _RegisterClip(_RegisterPart.axle),
                          child: child,
                        ),
                      ],
                    );
                  },
                  child: const Image(
                    image: AssetImage('assets/scene/register.webp'),
                    fit: BoxFit.fill,
                    excludeFromSemantics: true,
                  ),
                ),
                Positioned(
                  left: w * .26,
                  right: w * .30,
                  top: h * .273,
                  height: h * .188,
                  child: Semantics(
                    liveRegion: true,
                    label: '营业额 ${widget.balance} 元',
                    excludeSemantics: true,
                    child: AnimatedBuilder(
                      animation: _press,
                      builder: (context, _) {
                        final glow = math.sin(math.pi * _press.value);
                        return Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '¥${widget.balance}',
                              key: const ValueKey('balance'),
                              style: TextStyle(
                                color: Color.lerp(
                                  const Color(0xFFDDF797),
                                  Colors.white,
                                  glow,
                                ),
                                fontFamily: 'monospace',
                                fontSize: h * .18,
                                fontWeight: FontWeight.w700,
                                shadows: [
                                  Shadow(
                                    color: const Color(0xFFF1FA96)
                                        .withValues(alpha: .8 * glow),
                                    blurRadius: 12 * glow,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                if (widget.delta != 0)
                  Positioned(
                    right: -17,
                    top: -7,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.delta > 0
                            ? green
                            : const Color(0xFF605850),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        child: Text(
                          widget.delta > 0 ? '+¥1' : '−¥1',
                          style: const TextStyle(
                            color: cream,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

enum _RegisterPart { housing, handle, axle, foot }

class _RegisterClip extends CustomClipper<Path> {
  const _RegisterClip(this.part);

  final _RegisterPart part;

  @override
  Path getClip(Size size) {
    // Trace the brass handle on the 503 × 489 sprite. The shaft extends under
    // the fixed axle so the handle stays attached throughout the swing.
    final handle = Path()
      ..moveTo(452, 147)
      ..lineTo(503, 147)
      ..lineTo(503, 254)
      ..lineTo(468, 254)
      ..lineTo(457, 270)
      ..lineTo(442, 267)
      ..lineTo(449, 248)
      ..lineTo(453, 221)
      ..lineTo(453, 205)
      ..close();
    final shaft = Path.combine(
      PathOperation.intersect,
      handle,
      Path()..addRect(const Rect.fromLTRB(0, 0, 503, 254)),
    );
    final path = switch (part) {
      _RegisterPart.housing => Path.combine(
        PathOperation.difference,
        Path()..addRect(const Rect.fromLTWH(0, 0, 503, 489)),
        shaft,
      ),
      _RegisterPart.handle => handle,
      _RegisterPart.axle =>
        Path()
          ..moveTo(430, 254)
          ..cubicTo(436, 252, 449, 253, 464, 257)
          ..quadraticBezierTo(472, 263, 470, 277)
          ..quadraticBezierTo(466, 291, 447, 295)
          ..lineTo(426, 291)
          ..close(),
      _RegisterPart.foot =>
        Path()..addRRect(
          RRect.fromLTRBR(17, 461, 73, 489, const Radius.circular(9)),
        ),
    };
    return path.transform(
      Matrix4.diagonal3Values(size.width / 503, size.height / 489, 1).storage,
    );
  }

  @override
  bool shouldReclip(_RegisterClip oldClipper) => part != oldClipper.part;
}

class _OrderBubble extends StatelessWidget {
  const _OrderBubble({
    super.key,
    required this.order,
    required this.reaction,
    required this.portrait,
    required this.reduceMotion,
  });

  final Order order;
  final CustomerReaction? reaction;
  final bool portrait;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: reduceMotion
        ? Duration.zero
        : Duration(milliseconds: reaction == null ? 380 : 140),
    curve: Curves.easeOutCubic,
    builder: (context, progress, child) => Opacity(
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, (1 - progress) * 13),
        child: Transform.scale(scale: .94 + .06 * progress, child: child),
      ),
    ),
    child: CustomPaint(
      painter: _BubbleTail(portrait),
      child: Material(
        key: const ValueKey('dialogue-bubble'),
        color: cream,
        elevation: 4,
        shadowColor: const Color(0x51532C11),
        borderRadius: BorderRadius.circular(19),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: reaction == null ? 15 : 24,
            vertical: reaction == null ? 11 : 14,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (reaction == null) ...[
                SizedBox(
                  width: portrait ? 42 : 51,
                  height: portrait ? 44 : 54,
                  child: Image.asset(
                    order.fruit.image,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  reaction?.line ?? order.line,
                  key: ValueKey(
                    reaction == null ? 'order-sentence' : 'reaction-sentence',
                  ),
                  textAlign: TextAlign.center,
                  textWidthBasis: TextWidthBasis.longestLine,
                  style: fruitDisplay.copyWith(
                    fontSize: portrait ? 19 : 22,
                    height: 1.19,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _BubbleTail extends CustomPainter {
  const _BubbleTail(this.side);

  final bool side;

  @override
  void paint(Canvas canvas, Size size) {
    final tail = Path();
    if (side) {
      tail
        ..moveTo(size.width - 3, size.height * .68)
        ..lineTo(size.width + 11, size.height * .77)
        ..lineTo(size.width - 3, size.height * .86);
    } else {
      final center = size.width / 2;
      tail
        ..moveTo(center - 11, size.height - 2)
        ..lineTo(center + 7, size.height + 13)
        ..lineTo(center + 12, size.height - 2);
    }
    tail.close();
    canvas.drawPath(tail, Paint()..color = cream);
  }

  @override
  bool shouldRepaint(_BubbleTail oldDelegate) => oldDelegate.side != side;
}

class _FeedbackPaint extends CustomPainter {
  const _FeedbackPaint(this.happy, this.t);

  final bool happy;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (happy) {
      const colors = [
        gold,
        Color(0xFF73A989),
        Color(0xFFDD8778),
        Color(0xFFEDD29A),
      ];
      for (var i = 0; i < 23; i++) {
        final angle = i * math.pi * .58;
        final dx = math.cos(angle) * size.width * (.28 + (i % 4) * .074) * t;
        final dy =
            -math.sin(angle).abs() * size.height * .82 * t +
            size.height * .48 * t * t;
        canvas.save();
        canvas.translate(size.width / 2 + dx, size.height * .28 + dy);
        canvas.rotate(angle + 4 * t);
        final paint = Paint()
          ..color = colors[i % colors.length].withValues(alpha: 1 - t);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 8, height: 4),
            const Radius.circular(1),
          ),
          paint,
        );
        canvas.restore();
      }
    } else {
      final paint = Paint()
        ..color = const Color(0xFF77716C).withValues(alpha: .76 * (1 - t))
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3;
      for (var i = 0; i < 3; i++) {
        final x = size.width * (.24 + i * .047);
        final y = size.height * (.096 + .017 * i + .06 * t);
        canvas.drawLine(
          Offset(x, y),
          Offset(x, y + size.height * (.10 - .013 * i)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FeedbackPaint oldDelegate) =>
      oldDelegate.t != t || oldDelegate.happy != happy;
}
