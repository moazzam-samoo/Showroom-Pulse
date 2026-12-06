import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'brand.dart';
import 'config.dart';
import 'manager_controller.dart';

/// First screen: where the signing key and the Firebase service account are.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.controller, required this.config});
  final ManagerController controller;
  final ManagerConfig config;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late final key = TextEditingController(text: widget.config.keyPath);
  late final sa = TextEditingController(text: widget.config.serviceAccountPath);
  late final api = TextEditingController(text: widget.config.apiKey);

  @override
  void dispose() {
    key.dispose();
    sa.dispose();
    api.dispose();
    super.dispose();
  }

  Future<void> _browse(TextEditingController c, List<String> ext) async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ext);
    final p = r?.files.single.path;
    if (p != null) setState(() => c.text = p);
  }

  Future<void> _connect() async {
    final cfg = ManagerConfig(keyPath: key.text.trim(), serviceAccountPath: sa.text.trim(), apiKey: api.text.trim());
    await widget.controller.connect(cfg);
    if (widget.controller.connected) cfg.save();
  }

  Widget _path(String label, TextEditingController c, List<String> ext, String help) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              controller: c,
              decoration: InputDecoration(labelText: label, helperText: help, border: const OutlineInputBorder()),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OutlinedButton(onPressed: () => _browse(c, ext), child: const Text('Browse')),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Scaffold(
      body: Center(
        child: SizedBox(
          width: 720,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(
                  children: [
                    const AdminBrandMark(size: 56),
                    const SizedBox(width: 12),
                    Flexible(child: Text(adminAppName, style: Theme.of(context).textTheme.headlineSmall)),
                  ],
                ),
                const SizedBox(height: 8),
                const Text('Connect with your signing key and the Firebase service account. '
                    'Both stay on this PC; never put them in the project folder or share them.'),
                const SizedBox(height: 24),
                _path('Signing key', key, const ['key'], 'Made once with "license_admin keygen"'),
                _path('Firebase service account', sa, const ['json'],
                    'Firebase console → Project settings → Service accounts → Generate new private key'),
                TextField(
                  controller: api,
                  decoration: const InputDecoration(
                      labelText: 'Firebase web API key',
                      helperText: 'From lib/firebase_options.dart; only used to check the Firestore rule',
                      border: OutlineInputBorder()),
                ),
                if (c.error != null) ...[
                  const SizedBox(height: 16),
                  Text(c.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: c.busy ? null : _connect,
                    icon: c.busy
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.login),
                    label: const Text('Connect'),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showSettingsDialog(BuildContext context, ManagerController c, ManagerConfig config) =>
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Settings'),
        content: SizedBox(
          width: 620,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Firebase project: ${c.projectId}'),
            const SizedBox(height: 8),
            Text('Signing key: ${config.keyPath}'),
            Text('Service account: ${config.serviceAccountPath}'),
            const SizedBox(height: 12),
            const Text('Public key (must match lib/app/core/license/license_public_key.dart in the app):'),
            SelectableText(c.publicKey, style: const TextStyle(fontFamily: 'Consolas')),
            const SizedBox(height: 12),
            Text('Client apps can read licenses: '
                '${c.rulesOk == null ? 'unknown' : c.rulesOk! ? 'yes' : 'NO, add the rule below'}'),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              color: const Color(0xFFF1F5F9),
              child: const SelectableText(licensesRule, style: TextStyle(fontFamily: 'Consolas', fontSize: 12)),
            ),
            const SizedBox(height: 12),
            const Text('Back up the signing key: without it no license can be renewed; '
                'anyone who has it can make licenses.',
                style: TextStyle(color: Colors.red)),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(const ClipboardData(text: licensesRule)),
            child: const Text('Copy rule'),
          ),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
// Authored by: Moazzam Samoo
