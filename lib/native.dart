import 'package:flutter/services.dart';

/// Jembatan ke kode Android (MainActivity.kt): simpan JPG ke galeri,
/// bagikan, ambil foto dari galeri, dan simpan pengaturan kecil.
class Native {
  static const _ch = MethodChannel('cece/native');

  static Future<String?> saveJpg(Uint8List png, String name) {
    return _ch.invokeMethod<String>(
        'saveJpg', {'png': png, 'name': name, 'quality': 92});
  }

  static Future<void> share(String uri) async {
    await _ch.invokeMethod<bool>('share', {'uri': uri});
  }

  static Future<Uint8List?> pickImage() {
    return _ch.invokeMethod<Uint8List>('pickImage');
  }

  static Future<String?> getPref(String key) async {
    try {
      return await _ch.invokeMethod<String>('getPref', {'key': key});
    } catch (_) {
      return null;
    }
  }

  static Future<void> setPref(String key, String value) async {
    try {
      await _ch.invokeMethod<bool>('setPref', {'key': key, 'value': value});
    } catch (_) {}
  }
}
