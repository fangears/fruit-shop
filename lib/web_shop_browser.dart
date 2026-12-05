import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

const _apkFilename = String.fromEnvironment('FRUIT_SHOP_ANDROID_APK');

bool get showsAndroidDownload {
  if (_apkFilename.isEmpty) return false;
  final navigator = web.window.navigator;
  final platform = navigator
      .getProperty<JSObject?>('userAgentData'.toJS)
      ?.getProperty<JSString?>('platform'.toJS)
      ?.toDart;
  if (platform != null && platform.isNotEmpty && platform != 'Unknown') {
    return platform == 'Android';
  }
  return RegExp(
    r'\bAndroid\b',
    caseSensitive: false,
  ).hasMatch(navigator.userAgent);
}

void downloadAndroidApp() {
  final link = web.HTMLAnchorElement()
    ..href = 'downloads/$_apkFilename'
    ..download = _apkFilename;
  web.document.body!.appendChild(link);
  link.click();
  link.remove();
}

void reportShopStartup({required bool failed}) {
  web.window.dispatchEvent(
    web.Event(failed ? 'fruit-shop-load-error' : 'fruit-shop-ready'),
  );
}
