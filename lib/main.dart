import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'balance.dart' if (dart.library.js_interop) 'web_balance.dart';
import 'game.dart';
import 'shop_scene.dart';
import 'shop_chrome.dart';
import 'sound.dart';
import 'style.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  }
  runApp(const FruitShopApp());
}

class FruitShopApp extends StatelessWidget {
  const FruitShopApp({super.key, this.balance, this.audio});

  final BalanceStore? balance;
  final ShopSound? audio;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '水果小店',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: green, surface: cream),
      scaffoldBackgroundColor: canvas,
      fontFamilyFallback: kIsWeb ? const ['Fruit Shop CJK'] : null,
    ),
    home: _Shop(balance: balance, audio: audio),
  );
}

class _Shop extends StatefulWidget {
  const _Shop({this.balance, this.audio});

  final BalanceStore? balance;
  final ShopSound? audio;

  @override
  State<_Shop> createState() => _ShopState();
}

class _ShopState extends State<_Shop> with WidgetsBindingObserver {
  late final BalanceStore _balance = widget.balance ?? createBalanceStore();
  late final ShopSound _audio = widget.audio ?? ShopAudio();
  ShopGame? _shop;
  Timer? _timer;
  Timer? _feedbackDeadline;
  bool _hasError = false;
  bool _soundEnabled = true;
  bool _started = !kIsWeb;
  bool _starting = false;
  bool _active = true;
  bool _feedbackVisualDone = false;
  bool _feedbackAudioDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_open());
  }

  Future<void> _open() async {
    if (_hasError) setState(() => _hasError = false);
    try {
      final balance = await _balance.read();
      if (!mounted) return;
      setState(() => _shop = ShopGame(balance: balance));
      if (_started) {
        _audio.setPlaying(_soundEnabled && _active);
        _arrive();
      }
    } catch (error) {
      debugPrint('Opening the register: $error');
      if (mounted) setState(() => _hasError = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (_active == active) return;
    setState(() => _active = active);
    if (_shop == null || !_started) return;
    _audio.setPlaying(_soundEnabled && active);
    if (active) _schedule();
    if (!active) _timer?.cancel();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _feedbackDeadline?.cancel();
    _audio.dispose();
    super.dispose();
  }

  void _toggleSound() {
    if (_starting) return;
    if (kIsWeb && _started && !_soundEnabled) {
      unawaited(_enableWebSound());
      return;
    }
    setState(() => _soundEnabled = !_soundEnabled);
    if (_started && _shop != null) {
      _audio.setPlaying(_soundEnabled && _active);
    }
  }

  Future<bool> _tryUnlockAudio() async {
    try {
      await unlockAudio();
      return true;
    } catch (error) {
      debugPrint('Unlocking web audio: $error');
      return false;
    }
  }

  Future<void> _enableWebSound() async {
    setState(() => _starting = true);
    final enabled = await _tryUnlockAudio();
    if (!mounted) return;
    setState(() {
      _starting = false;
      _soundEnabled = enabled;
    });
    _audio.setPlaying(enabled && _active);
    if (enabled) {
      _repeatOrder();
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('暂时无法播放声音，请再试一次。')));
    }
  }

  Future<void> _startWebShop() async {
    if (_started || _starting || _shop == null) return;
    setState(() => _starting = true);
    final enabled = _soundEnabled && await _tryUnlockAudio();
    if (!mounted) return;
    setState(() {
      _starting = false;
      _started = true;
      _soundEnabled = enabled;
    });
    _audio.setPlaying(enabled && _active);
    _arrive();
  }

  Duration _motion(Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

  void _after(Duration duration, VoidCallback next) {
    _timer?.cancel();
    _timer = null;
    if (!_active) return;
    _timer = Timer(duration, () {
      _timer = null;
      next();
    });
  }

  void _schedule() {
    final shop = _shop;
    if (shop == null || !_active) return;
    switch (shop.phase) {
      case ShopPhase.arriving:
        _arrive();
      case ShopPhase.sold || ShopPhase.rejected:
        if (_feedbackVisualDone) {
          _finishFeedbackIfReady();
        } else {
          _after(ShopTiming.reaction, () {
            _feedbackVisualDone = true;
            _finishFeedbackIfReady();
          });
        }
      case ShopPhase.leaving:
        _after(_motion(ShopTiming.departure), () {
          setState(shop.finishExit);
          _schedule();
        });
      case ShopPhase.refilling:
        _after(_motion(ShopTiming.refill), () {
          setState(shop.finishRefill);
          _schedule();
        });
      default:
        break;
    }
  }

  void _arrive() {
    _after(_motion(ShopTiming.arrival), () {
      setState(_shop!.arrive);
      _repeatOrder();
    });
  }

  void _repeatOrder() {
    final shop = _shop;
    if (shop == null || !shop.waiting || !_active || !_soundEnabled) return;
    unawaited(_audio.speak(shop.order.audio));
  }

  void _pronounce(Fruit fruit) {
    if (_active && _soundEnabled && (_shop?.waiting ?? false)) {
      unawaited(_audio.speak(fruit.wordAudio, word: true));
    }
  }

  Future<void> _drop(Delivery delivery) async {
    final shop = _shop!;
    if (!shop.beginDrop(delivery.fruit, delivery.sequence)) return;
    setState(() => _hasError = false);
    final correct = delivery.fruit == shop.order.fruit;
    try {
      final saved = await _balance.apply(correct ? 1 : -1);
      if (!mounted) return;
      setState(() => shop.applySale(correct: correct, savedBalance: saved));
      if (correct && _active && _soundEnabled) _audio.effect('register');
      _startFeedback(shop.reaction!);
    } catch (error) {
      debugPrint('Saving the register: $error');
      if (!mounted) return;
      setState(() {
        shop.cancelSale();
        _hasError = true;
      });
    }
  }

  void _startFeedback(CustomerReaction reaction) {
    _feedbackDeadline?.cancel();
    _feedbackVisualDone = false;
    _feedbackAudioDone = !_active || !_soundEnabled;
    final order = _shop!.order;
    if (!_feedbackAudioDone) {
      _feedbackDeadline = Timer(
        const Duration(milliseconds: 4200),
        () => _completeFeedbackAudio(order, reaction),
      );
      unawaited(
        _audio
            .speak(reaction.audio(order.voice))
            .then(
              (_) => _completeFeedbackAudio(order, reaction),
              onError: (Object error, StackTrace stack) {
                debugPrint('Reaction audio: $error');
                _completeFeedbackAudio(order, reaction);
              },
            ),
      );
    }
    _schedule();
  }

  void _completeFeedbackAudio(Order order, CustomerReaction reaction) {
    if (!mounted ||
        _shop?.order != order ||
        _shop?.reaction != reaction ||
        _feedbackAudioDone) {
      return;
    }
    _feedbackDeadline?.cancel();
    _feedbackAudioDone = true;
    _finishFeedbackIfReady();
  }

  void _finishFeedbackIfReady() {
    if (!_feedbackVisualDone || !_feedbackAudioDone || !_active) return;
    final shop = _shop!;
    setState(shop.finishFeedback);
    _schedule();
  }

  @override
  Widget build(BuildContext context) {
    final shop = _shop;
    return Scaffold(
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (shop == null || !_started)
              const Image(
                image: AssetImage('assets/scene/room.webp'),
                fit: BoxFit.cover,
              )
            else
              ShopScene(
                game: shop,
                active: _active,
                onPronounce: _pronounce,
                onRepeat: _repeatOrder,
                onDrop: _drop,
                onEffect: _audio.effect,
              ),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 10,
              left: MediaQuery.paddingOf(context).left + 14,
              right: MediaQuery.paddingOf(context).right + 14,
              child: ShopChrome(
                soundEnabled: _soundEnabled,
                onToggle: _toggleSound,
              ),
            ),
            if (shop == null)
              Center(
                child: _hasError
                    ? FilledButton(
                        onPressed: _open,
                        child: const Text('重新打开收银机'),
                      )
                    : const CircularProgressIndicator(),
              ),
            if (shop != null && !_started)
              Center(
                child: FilledButton(
                  onPressed: _starting ? null : _startWebShop,
                  child: const Text('开始营业'),
                ),
              ),
            if (shop != null && _hasError)
              Align(
                alignment: Alignment.topCenter,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 62),
                    child: Material(
                      color: cream,
                      borderRadius: BorderRadius.circular(18),
                      child: const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('收银机暂时无法记账，请再拖一次。'),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
