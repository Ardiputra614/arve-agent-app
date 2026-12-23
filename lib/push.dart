import 'package:flutter/services.dart';

import 'api.dart';

/// Notifikasi HP lewat Firebase. Setelannya diambil dari server ARVE Agent (2.19.0+), jadi APK tidak perlu
/// google-services.json. Bagian Android ada di MainActivity.kt dan Push.kt.
class Push {
  static const _native = MethodChannel('arve/push');

  /// Kesalahan pendaftaran terakhir, untuk ditampilkan di Settings.
  static String? lastError;

  /// Daftarkan HP ini bila server sudah punya setelan Firebase, atau matikan bila sudah dilepas.
  static Future<void> sync() async {
    if (!Api.instance.loggedIn) return;
    try {
      final st = await Api.instance.get('/push/config') as Map;
      if (st['enabled'] != true) {
        await _native.invokeMethod('disable');
        lastError = null;
        return;
      }
      final token = await _native
          .invokeMethod<String>('register', Map<String, String>.from(st['app'] as Map))
          .timeout(const Duration(seconds: 30));
      await Api.instance.post('/push/devices', {'token': token, 'name': 'Android'});
      lastError = null;
    } on MissingPluginException {
      // bukan Android
    } on PlatformException catch (e) {
      lastError = e.message;
    } on ApiError catch (e) {
      if (e.code != 404) lastError = e.message; // 404 = server lama
    } catch (e) {
      lastError = e.toString();
    }
  }

  /// false bila notifikasi aplikasi ini diblokir di pengaturan HP.
  static Future<bool> allowed() async {
    try {
      return await _native.invokeMethod<bool>('allowed') ?? true;
    } catch (_) {
      return true;
    }
  }
}
