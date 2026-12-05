import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'balance.dart' if (dart.library.js_interop) 'web_balance.dart';
import 'game.dart';
import 'pet_lane.dart';
import 'shop_browser.dart' if (dart.library.js_interop) 'web_shop_browser.dart';
import 'shop_chrome.dart';
import 'shop_scene.dart';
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
  bool _imageLoadFailed = false;
  bool _soundEnabled = !kIsWeb;
  bool _webSoundUnlocked = false;
  bool _unlockingSound = false;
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
    if (_hasError || _imageLoadFailed) {
      setState(() {
        _hasError = false;
        _imageLoadFailed = false;
      });
    }
    final int balance;
    try {
      balance = await _balance.read();
    } catch (error) {
      debugPrint('Opening the register: $error');
      if (!mounted) return;
      setState(() => _hasError = true);
      await _reportStartupAfterFrame();
      return;
    }
    if (!mounted) return;
    final shop = ShopGame(balance: balance);
    if (kIsWeb) {
      prepareOpeningAudio(shop.order.audio);
      try {
        await _loadOpeningImages(shop);
      } catch (error) {
        debugPrint('Loading opening images: $error');
        if (!mounted) return;
        setState(() => _imageLoadFailed = true);
        await _reportStartupAfterFrame(failed: true);
        return;
      }
      if (!mounted) return;
    }
    setState(() {
      _shop = shop;
      if (kIsWeb) _soundEnabled = _webSoundUnlocked = audioCanStart();
    });
    _audio.setPlaying(_soundEnabled && _active);
    await _reportStartupAfterFrame();
    if (mounted) _arrive();
  }

  Future<void> _loadOpeningImages(ShopGame shop) async {
    final customer = shop.order.customer.name;
    final paths = [
      'assets/scene/room.webp',
      'assets/scene/leaves.webp',
      'assets/scene/shelf.webp',
      'assets/scene/tabletop.webp',
      'assets/scene/register.webp',
      for (final fruit in shop.shelf) fruit.image,
      'assets/poses/$customer-wait1.webp',
      'assets/poses/$customer-wait2.webp',
      for (final pet in PetKind.values) ...[
        'assets/pets/${pet.name}0.webp',
        'assets/pets/${pet.name}1.webp',
      ],
    ];
    await Future.wait(
      paths.map((path) async {
        Object? failure;
        await precacheImage(
          AssetImage(path),
          context,
          onError: (error, _) => failure = error,
        );
        if (failure case final error?) throw error;
      }),
      eagerError: true,
    );
  }

  Future<void> _reportStartupAfterFrame({bool failed = false}) async {
    if (!kIsWeb) return;
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) reportShopStartup(failed: failed);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (_active == active) return;
    setState(() => _active = active);
    if (_shop == null) return;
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
    if (_unlockingSound) return;
    if (kIsWeb && !_soundEnabled) {
      unawaited(_enableWebSound(_playOrder, showError: true));
      return;
    }
    setState(() => _soundEnabled = !_soundEnabled);
    if (_shop != null) {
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

  Future<void> _enableWebSound(
    VoidCallback play, {
    bool showError = false,
  }) async {
    if (_unlockingSound) return;
    _unlockingSound = true;
    final enabled = await _tryUnlockAudio();
    if (!mounted) return;
    _unlockingSound = false;
    setState(() {
      _soundEnabled = enabled;
      if (enabled) _webSoundUnlocked = true;
    });
    _audio.setPlaying(enabled && _active);
    if (enabled) {
      play();
    } else if (showError) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('暂时无法播放声音，请再试一次。')));
    }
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
      _playOrder();
    });
  }

  void _repeatOrder() {
    if (kIsWeb && !_webSoundUnlocked) {
      unawaited(_enableWebSound(_playOrder));
      return;
    }
    _playOrder();
  }

  void _playOrder() {
    final shop = _shop;
    if (shop == null || !shop.waiting || !_active || !_soundEnabled) return;
    unawaited(_audio.speak(shop.order.audio));
  }

  void _pronounce(Fruit fruit) {
    void play() {
      if (_active && _soundEnabled && (_shop?.waiting ?? false)) {
        unawaited(_audio.speak(fruit.wordAudio, word: true));
      }
    }

    if (kIsWeb && !_webSoundUnlocked) {
      unawaited(_enableWebSound(play));
    } else {
      play();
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
            if (shop == null && !kIsWeb)
              const Image(
                image: AssetImage('assets/scene/room.webp'),
                fit: BoxFit.cover,
              )
            else if (shop != null)
              ShopScene(
                game: shop,
                active: _active,
                onPronounce: _pronounce,
                onRepeat: _repeatOrder,
                onDrop: _drop,
                onEffect: _audio.effect,
              ),
            if (!kIsWeb || shop != null)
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
                child: _hasError || _imageLoadFailed
                    ? FilledButton(
                        onPressed: _open,
                        child: Text(_imageLoadFailed ? '重新加载' : '重新打开收银机'),
                      )
                    : const CircularProgressIndicator(),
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
