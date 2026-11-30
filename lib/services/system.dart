// Nativní funkce (Android): režim Nerušit během testu a lokální oznámení.
// Na Windows jsou metody bezpečně bez efektu (aplikace použije vlastní dialog).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

class SystemBridge {
  static const _ch = MethodChannel('cz.prijimacky/system');

  static bool get isAndroid => Platform.isAndroid;

  /// Má aplikace oprávnění měnit režim Nerušit (Notification policy access)?
  static Future<bool> hasDndAccess() async {
    if (!isAndroid) return false;
    try {
      return await _ch.invokeMethod<bool>('hasDndAccess') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Otevře systémové nastavení, kde uživatel povolí přístup k režimu Nerušit.
  static Future<void> requestDndAccess() async {
    if (!isAndroid) return;
    try {
      await _ch.invokeMethod('requestDndAccess');
    } catch (_) {}
  }

  /// Zapne/vypne potlačení oznámení (bez zvuku, vibrací a vyskakování).
  /// Původní stav si pamatuje nativní strana a při vypnutí ho obnoví.
  static Future<void> setDnd(bool on) async {
    if (!isAndroid) return;
    try {
      await _ch.invokeMethod('setDnd', {'on': on});
    } catch (_) {}
  }

  static Future<void> ensureNotificationPermission() async {
    if (!isAndroid) return;
    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }
  }

  /// Zobrazí oznámení (kanál s vysokou prioritou).
  static Future<void> notify(String title, String body) async {
    if (!isAndroid) return;
    try {
      await _ch.invokeMethod('notify', {'title': title, 'body': body});
    } catch (_) {}
  }
}
