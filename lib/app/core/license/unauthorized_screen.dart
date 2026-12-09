import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import '../constants/app_colors.dart';
import 'license_code_dialog.dart';
import 'license_links.dart';

typedef LicenseRetry = Future<({bool authorized, String deviceId, bool needsInternet})> Function();

/// WL01 · First launch and WL02 · Waiting (plan website-admin-windows-updates.md
/// §9, §12.7). The PC has no license: it shows the PC ID with Copy, opens the
/// website's request form with the PC ID filled in, or WhatsApp, and checks
/// for the license every minute. As soon as the License Manager approves,
/// the app opens by itself. The app sends nothing itself.
class UnauthorizedScreen extends StatefulWidget {
  final String deviceId;
  final bool needsInternet;
  final LicenseRetry? onRetry;
  final VoidCallback? onAuthorized;

  /// How often the screen looks for the license on its own.
  final Duration checkEvery;

  const UnauthorizedScreen({
    super.key,
    required this.deviceId,
    this.needsInternet = false,
    this.onRetry,
    this.onAuthorized,
    this.checkEvery = const Duration(minutes: 1),
  });

  @override
  State<UnauthorizedScreen> createState() => _UnauthorizedScreenState();
}

class _UnauthorizedScreenState extends State<UnauthorizedScreen> with WindowListener {
  bool _checking = false;
  bool _offline = false;

  /// The website or WhatsApp was opened: show "Waiting for approval".
  bool _waiting = false;
  String _whatsApp = LicenseLinks.defaultWhatsApp;
  Timer? _timer;
  DateTime? _lastCheck;

  bool get _hasPcId => widget.deviceId.isNotEmpty && widget.deviceId != 'UNKNOWN_DEVICE_ID' && widget.deviceId != 'UNSUPPORTED_PLATFORM';

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _offline = widget.needsInternet;
    LicenseLinks.loadWhatsApp().then((n) {
      if (mounted) setState(() => _whatsApp = n);
    });
    _timer = Timer.periodic(widget.checkEvery, (_) => _check(quiet: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowClose() {
    // main.dart sets setPreventClose(true); with no database open here, the
    // process simply ends, and the next start checks the license again.
    exit(0);
  }

  Future<void> _check({bool quiet = false}) async {
    if (_checking || widget.onRetry == null) return;
    setState(() => _checking = true);
    final result = await widget.onRetry!.call();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _offline = result.needsInternet;
      _lastCheck = DateTime.now();
    });
    if (result.authorized) {
      _timer?.cancel();
      widget.onAuthorized?.call();
      return;
    }
    if (!quiet) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result.needsInternet
            ? 'No internet. Connect to the internet, then press Check again.'
            : 'No license yet. It opens by itself once it is approved.'),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _open(Uri uri) async {
    await LicenseLinks.open(uri);
    if (mounted) setState(() => _waiting = true);
  }

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.deviceId));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('PC ID copied'),
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.darkBackground,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Image.asset('assets/app_logo.jpeg', width: 76, height: 76),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _waiting ? 'Waiting for approval' : 'This PC needs a license',
                    key: const Key('licenseTitle'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: AppColors.darkTextPrimary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _waiting
                        ? 'Your request is with us. This screen checks every minute and opens Showroom Pulse '
                            'by itself as soon as your license is approved. Keep the internet on.'
                        : 'Start your free 15-day trial: send a request on our website. Your PC ID is filled in for you.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, height: 1.5, color: AppColors.darkTextSecondary),
                  ),
                  const SizedBox(height: 24),
                  _PcIdCard(deviceId: widget.deviceId, onCopy: _hasPcId ? _copy : null),
                  const SizedBox(height: 20),
                  if (_offline)
                    const _Note(
                      key: Key('offlineNote'),
                      icon: Icons.wifi_off_rounded,
                      color: AppColors.darkWarning,
                      text: 'No internet. The license is checked online the first time; after that the app works offline.',
                    ),
                  if (_offline) const SizedBox(height: 16),
                  ElevatedButton.icon(
                    key: const Key('requestOnWebsite'),
                    onPressed: _hasPcId ? () => _open(LicenseLinks.request(widget.deviceId)) : null,
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: Text(_waiting ? 'Open the request page again' : 'Request free trial on website'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.darkPrimary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('openWhatsApp'),
                          onPressed: _hasPcId ? () => _open(LicenseLinks.whatsApp(widget.deviceId, number: _whatsApp)) : null,
                          icon: const Icon(Icons.chat_outlined, size: 18),
                          label: const Text('Message on WhatsApp'),
                          style: _outlined,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('checkAgain'),
                          onPressed: _checking ? null : () => _check(),
                          icon: _checking
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(_checking ? 'Checking…' : 'Check again'),
                          style: _outlined,
                        ),
                      ),
                    ],
                  ),
                  if (_lastCheck != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Last checked at ${TimeOfDay.fromDateTime(_lastCheck!).format(context)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, color: AppColors.darkTextMuted),
                    ),
                  ],
                  const SizedBox(height: 24),
                  const _Steps(),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton.icon(
                      key: const Key('haveLicenseCode'),
                      onPressed: () async {
                        final check = await showLicenseCodeDialog(context);
                        if (check != null) widget.onAuthorized?.call();
                      },
                      icon: const Icon(Icons.vpn_key_outlined, color: AppColors.darkPrimary),
                      label: const Text('I have a license code or file', style: TextStyle(color: AppColors.darkPrimary)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static final _outlined = OutlinedButton.styleFrom(
    foregroundColor: AppColors.darkTextPrimary,
    side: const BorderSide(color: AppColors.darkBorderInput),
    padding: const EdgeInsets.symmetric(vertical: 14),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );
}

class _PcIdCard extends StatelessWidget {
  const _PcIdCard({required this.deviceId, required this.onCopy});
  final String deviceId;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
        decoration: BoxDecoration(
          color: AppColors.darkSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.darkBorderInput),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('YOUR PC ID',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.4, color: AppColors.darkTextMuted)),
                  const SizedBox(height: 6),
                  SelectableText(
                    onCopy == null ? 'This PC could not be identified. Restart the app or contact us.' : deviceId,
                    key: const Key('pcId'),
                    style: const TextStyle(fontSize: 16, fontFamily: 'Consolas', color: AppColors.darkTextPrimary),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              key: const Key('copyPcId'),
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copy'),
            ),
          ],
        ),
      );
}

class _Steps extends StatelessWidget {
  const _Steps();

  @override
  Widget build(BuildContext context) => const _Note(
        icon: Icons.info_outline_rounded,
        color: AppColors.darkPrimary,
        text: '1. Send the request on the website (or WhatsApp).\n'
            '2. We approve it, usually within a few hours.\n'
            '3. This screen opens Showroom Pulse by itself. To extend later or buy Lifetime, use Settings → License.',
      );
}

class _Note extends StatelessWidget {
  const _Note({super.key, required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 13, height: 1.5, color: AppColors.darkTextSecondary))),
          ],
        ),
      );
}

/// Minimal MaterialApp wrapper that only shows the UnauthorizedScreen.
class UnauthorizedApp extends StatelessWidget {
  final String deviceId;
  final bool needsInternet;
  final LicenseRetry? onRetry;
  final VoidCallback? onAuthorized;
  const UnauthorizedApp({
    super.key,
    required this.deviceId,
    this.needsInternet = false,
    this.onRetry,
    this.onAuthorized,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Showroom Pulse',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: AppColors.darkBackground),
      home: UnauthorizedScreen(
        deviceId: deviceId,
        needsInternet: needsInternet,
        onRetry: onRetry,
        onAuthorized: onAuthorized,
      ),
    );
  }
}

// Authored by: Moazzam Samoo
