import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'fullscreen.dart' if (dart.library.js_interop) 'web_fullscreen.dart';
import 'shop_browser.dart' if (dart.library.js_interop) 'web_shop_browser.dart';
import 'style.dart';

class ShopChrome extends StatelessWidget {
  const ShopChrome({
    super.key,
    required this.soundEnabled,
    required this.onToggle,
  });

  final bool soundEnabled;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _WoodCase(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                child: Text(
                  '水果小店',
                  style: TextStyle(
                    color: Color(0xFF59341D),
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    shadows: [
                      Shadow(color: Color(0xBFFFE6A0), offset: Offset(0, 1)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      _WoodButton(
        key: const ValueKey('sound-switch'),
        label: soundEnabled ? '关闭声音' : '开启声音',
        onPressed: onToggle,
        icon: soundEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
      ),
      if (kIsWeb) ...[const SizedBox(width: 8), const _FullscreenButton()],
      if (showsAndroidDownload) ...[
        const SizedBox(width: 8),
        _WoodButton(
          key: const ValueKey('android-download'),
          label: '下载安卓 APP',
          onPressed: () {
            showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: const Text('下载安卓 APP'),
                content: const Text('下载开始后，可在浏览器的下载列表中查看进度。'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('取消'),
                  ),
                  FilledButton(
                    onPressed: () {
                      downloadAndroidApp();
                      Navigator.of(dialogContext).pop();
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(const SnackBar(content: Text('已请求下载')));
                    },
                    child: const Text('下载 APK'),
                  ),
                ],
              ),
            );
          },
          icon: Icons.download_rounded,
        ),
      ],
    ],
  );
}

class _FullscreenButton extends StatefulWidget {
  const _FullscreenButton();

  @override
  State<_FullscreenButton> createState() => _FullscreenButtonState();
}

class _FullscreenButtonState extends State<_FullscreenButton> {
  final _fullscreen = Fullscreen();
  bool _pending = false;

  Future<void> _toggle() async {
    if (_pending) return;
    setState(() => _pending = true);
    try {
      await _fullscreen.toggle();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('无法切换全屏，请再试一次。')));
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  @override
  void dispose() {
    _fullscreen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _fullscreen,
    builder: (context, child) {
      final active = _fullscreen.active;
      final available = active || _fullscreen.available;
      return _WoodButton(
        key: const ValueKey('fullscreen-switch'),
        label: active
            ? '退出全屏'
            : available
            ? '全屏'
            : '当前浏览器不支持全屏',
        onPressed: available && !_pending ? _toggle : null,
        icon: active ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
      );
    },
  );
}

class _WoodButton extends StatelessWidget {
  const _WoodButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      label: label,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: _WoodCase(
          child: IconButton(
            onPressed: onPressed,
            style: IconButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: const Color(0xFFFFDC8C),
              backgroundColor: const Color(0xFF6E4325),
              side: const BorderSide(color: Color(0xFFEDB767), width: 1.5),
            ),
            icon: Icon(
              icon,
              shadows: const [Shadow(color: ink, blurRadius: 1)],
            ),
          ),
        ),
      ),
    ),
  );
}

class _WoodCase extends StatelessWidget {
  const _WoodCase({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: const Color(0xFFAA6835), width: 1.5),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFDEA1), Color(0xFFDB9C57), Color(0xFFAD6938)],
        stops: [0, .58, 1],
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x7349291A),
          offset: Offset(0, 3),
          blurRadius: 4,
        ),
      ],
    ),
    child: CustomPaint(
      painter: const _WoodGrain(),
      child: Padding(padding: const EdgeInsets.all(3), child: child),
    ),
  );
}

class _WoodGrain extends CustomPainter {
  const _WoodGrain();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x35864E27)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (final fraction in [.17, .31, .62, .73, .84]) {
      final y = size.height * fraction;
      final inset = 5 + 3 * math.cos(fraction * 19);
      canvas.drawPath(
        Path()
          ..moveTo(inset, y)
          ..quadraticBezierTo(
            size.width * .66,
            y + 7 * fraction,
            size.width - inset,
            y,
          ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WoodGrain oldDelegate) => false;
}
