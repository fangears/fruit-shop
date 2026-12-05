import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

class Fullscreen extends ChangeNotifier {
  Fullscreen() {
    web.document.addEventListener('fullscreenchange', _onChange);
  }

  late final _onChange = ((web.Event _) => notifyListeners()).toJS;

  bool get available =>
      web.document.getProperty<JSBoolean?>('fullscreenEnabled'.toJS)?.toDart ??
      false;
  bool get active => web.document.fullscreenElement != null;

  Future<void> toggle() async {
    if (active) {
      await web.document.exitFullscreen().toDart;
    } else {
      await web.document.documentElement!.requestFullscreen().toDart;
    }
  }

  @override
  void dispose() {
    web.document.removeEventListener('fullscreenchange', _onChange);
    super.dispose();
  }
}
