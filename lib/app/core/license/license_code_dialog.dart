import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'signed_license.dart';

/// Opens the "Enter license code" dialog. Returns the new check when a code
/// was installed, or null when cancelled. Works without GetX (license gate).
Future<LicenseCheck?> showLicenseCodeDialog(BuildContext context) =>
    showDialog<LicenseCheck>(
      context: context,
      builder: (_) => const LicenseCodeDialog(),
    );

class LicenseCodeDialog extends StatefulWidget {
  const LicenseCodeDialog({super.key});

  @override
  State<LicenseCodeDialog> createState() => _LicenseCodeDialogState();
}

class _LicenseCodeDialogState extends State<LicenseCodeDialog> {
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _importFile() async {
    final picked = await FilePicker.platform.pickFiles(
      dialogTitle: 'Choose the license file',
      type: FileType.custom,
      allowedExtensions: const ['lic'],
    );
    final path = picked?.files.single.path;
    if (path == null) return;
    _code.text = (await File(path).readAsString()).trim();
    await _activate();
  }

  Future<void> _activate() async {
    if (_code.text.trim().isEmpty) {
      setState(() => _error = 'Paste the license code first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final check = await SignedLicense.install(_code.text);
      if (mounted) Navigator.of(context).pop(check);
    } on LicenseException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Enter license code'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paste the code you received (it starts with SPL1.), or import '
              'the .lic file. The code is checked on this PC; no internet is needed.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('licenseCodeField'),
              controller: _code,
              minLines: 3,
              maxLines: 6,
              style: const TextStyle(fontFamily: 'Consolas', fontSize: 12),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'SPL1.…',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!,
                  key: const Key('licenseCodeError'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: _busy ? null : _importFile,
          icon: const Icon(Icons.file_open_outlined),
          label: const Text('Import file'),
        ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _activate,
          child: const Text('Activate'),
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
