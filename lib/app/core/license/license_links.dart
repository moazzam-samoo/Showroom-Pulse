import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Where a customer asks for a license (plan website-admin-windows-updates.md
/// §12.7): the app never fills a form and never writes to Firebase for a
/// license. It opens the website with the PC ID filled in, or WhatsApp.
class LicenseLinks {
  LicenseLinks._();

  static const website = 'https://showroompulse.web.app';

  /// Built-in WhatsApp number; `billing/config.whatsapp` replaces it when online.
  static const defaultWhatsApp = '0323-2224008';

  /// `/contact/?pc=<PC ID>&topic=trial|extend|lifetime`: the website skips
  /// the topic question and locks the PC ID.
  static Uri request(String pcId, {String topic = 'trial'}) =>
      Uri.parse('$website/contact/?pc=${Uri.encodeQueryComponent(pcId.trim())}&topic=$topic');

  static Uri changelog() => Uri.parse('$website/releases/');

  /// `0323-2224008` → `923232224008`.
  static String toE164(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('92')) return digits;
    if (digits.startsWith('0')) return '92${digits.substring(1)}';
    return digits;
  }

  static Uri whatsApp(String pcId, {String number = defaultWhatsApp, String topic = 'trial'}) {
    final what = switch (topic) {
      'extend' => 'extend my Showroom Pulse license',
      'lifetime' => 'buy the Showroom Pulse Lifetime license',
      _ => 'start the free Showroom Pulse trial',
    };
    final text = 'Assalam o Alaikum, I want to $what.\nPC ID: ${pcId.trim()}';
    return Uri.parse('https://wa.me/${toE164(number)}?text=${Uri.encodeComponent(text)}');
  }

  /// Opens [uri] in the default browser or WhatsApp. Replaced in tests.
  static Future<void> Function(Uri uri) open = _openWithWindows;

  static Future<void> _openWithWindows(Uri uri) async {
    if (!Platform.isWindows) return;
    await Process.start('rundll32', ['url.dll,FileProtocolHandler', uri.toString()]);
  }

  /// The WhatsApp number set in the License Manager (`billing/config.whatsapp`),
  /// or [defaultWhatsApp] offline. Replaced in tests.
  static Future<String> Function() loadWhatsApp = _loadWhatsApp;

  static Future<String> _loadWhatsApp() async {
    try {
      final d = await FirebaseFirestore.instance.doc('billing/config').get().timeout(const Duration(seconds: 6));
      final v = d.data()?['whatsapp'];
      return v is String && v.trim().isNotEmpty ? v.trim() : defaultWhatsApp;
    } catch (_) {
      return defaultWhatsApp;
    }
  }
}

// Authored by: Moazzam Samoo
