import 'package:flutter/material.dart';
import 'package:license_admin/showroom_repository.dart';

import 'close_route.dart';
import 'manager_controller.dart';

/// LM02 · Move license: the same plan and end date on a new PC; the old PC
/// turns read-only at its next online check.
Future<Showroom?> showMoveDialog(BuildContext context, ManagerController controller, Showroom showroom) =>
    showDialog<Showroom>(
      context: context,
      builder: (_) => MoveDialog(controller: controller, showroom: showroom),
    );

class MoveDialog extends StatefulWidget {
  const MoveDialog({super.key, required this.controller, required this.showroom});
  final ManagerController controller;
  final Showroom showroom;

  @override
  State<MoveDialog> createState() => _MoveDialogState();
}

class _MoveDialogState extends State<MoveDialog> {
  late String from = widget.showroom.devices.first;
  final to = TextEditingController();
  final note = TextEditingController();
  String? error;
  bool saving = false;

  @override
  void dispose() {
    to.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final r = await widget.controller.move(widget.showroom.id, fromPc: from, toPc: to.text, note: note.text);
      if (mounted) closeOwnRoute(context, r);
    } catch (e) {
      if (mounted) setState(() => error = e is ArgumentError ? '${e.message}' : '$e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.showroom;
    final moves = widget.controller.repo.movesInLastYear(widget.controller.history);
    return AlertDialog(
      title: Text('Move ${s.name}\'s license'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('For a new or repaired PC. The new PC gets the same plan and end date; '
                'the old PC turns read-only at its next online check.'),
            const SizedBox(height: 8),
            Text(
              moves == 0 ? 'Not moved in the last 12 months.' : 'Moved $moves time${moves == 1 ? '' : 's'} in the last 12 months.',
              key: const Key('m-moves'),
              style: TextStyle(color: moves == 0 ? null : const Color(0xFFF59E0B), fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            if (s.devices.length > 1)
              DropdownButtonFormField<String>(
                key: const Key('m-from'),
                initialValue: from,
                decoration: const InputDecoration(labelText: 'Old PC', border: OutlineInputBorder()),
                items: [for (final d in s.devices) DropdownMenuItem(value: d, child: Text(d))],
                onChanged: (v) => setState(() => from = v ?? from),
              )
            else
              Text('Old PC: $from', key: const Key('m-from')),
            const SizedBox(height: 12),
            TextField(
              key: const Key('m-to'),
              controller: to,
              decoration: const InputDecoration(
                  labelText: 'New PC ID', hintText: 'From the new PC\'s blocked screen', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('m-note'),
              controller: note,
              decoration: const InputDecoration(
                  labelText: 'Note', hintText: 'New motherboard, Windows reinstalled ...', border: OutlineInputBorder()),
            ),
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(error!, key: const Key('m-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          key: const Key('m-confirm'),
          onPressed: saving ? null : _confirm,
          child: const Text('Move & publish'),
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
