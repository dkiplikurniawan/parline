import 'package:flutter/material.dart';

import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';

enum ReasonMode { modify, reject }

const reasonMinLength = 3;
const reasonMaxLength = 500;

/// Validation shared with the server rule (3-500 characters after trimming).
String? validateReason(String text, {required String required, required String tooLong}) {
  final trimmed = text.trim();
  if (trimmed.length < reasonMinLength) return required;
  if (trimmed.length > reasonMaxLength) return tooLong;
  return null;
}

/// S17: mandatory reason with chips that prefill the text. Returns the trimmed reason.
Future<String?> showReasonSheet(
  BuildContext context,
  ReasonMode mode, {
  int changes = 0,
  String? serverError,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) => ReasonSheet(mode: mode, changes: changes, serverError: serverError),
);

class ReasonSheet extends StatefulWidget {
  const ReasonSheet({required this.mode, this.changes = 0, this.serverError, super.key});

  final ReasonMode mode;

  /// Number of edited lines (modify), shown on the CTA.
  final int changes;

  /// Server validation message to show on open (e.g. OVERRIDE_REASON_REQUIRED).
  final String? serverError;

  @override
  State<ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends State<ReasonSheet> {
  final _text = TextEditingController();
  final _chips = <String>{};
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = widget.serverError;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _toggle(String chip) {
    setState(() {
      if (!_chips.remove(chip)) _chips.add(chip);
      _text.text = _chips.join('; ');
      _error = null;
    });
  }

  void _submit() {
    final l10n = context.l10n;
    final error = validateReason(
      _text.text,
      required: l10n.reasonRequired,
      tooLong: l10n.reasonTooLong,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(_text.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final reject = widget.mode == ReasonMode.reject;
    final chips = [
      l10n.chipPromotion,
      l10n.chipSupplier,
      l10n.chipEvent,
      l10n.chipStorage,
      l10n.chipForecast,
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Space.s4, 0, Space.s4, Space.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              reject ? l10n.reasonTitleReject : l10n.reasonTitleModify,
              style: context.text.titleLarge,
            ),
            const SizedBox(height: Space.s3),
            Wrap(
              spacing: Space.s2,
              runSpacing: Space.s2,
              children: [
                for (final chip in chips)
                  FilterChip(
                    label: Text(chip),
                    selected: _chips.contains(chip),
                    onSelected: (_) => _toggle(chip),
                  ),
              ],
            ),
            const SizedBox(height: Space.s4),
            TextField(
              controller: _text,
              maxLines: 4,
              minLines: 2,
              maxLength: reasonMaxLength,
              onChanged: (_) => setState(() => _error = null),
              decoration: InputDecoration(labelText: l10n.reasonField, errorText: _error),
            ),
            Text(
              l10n.auditNote,
              style: context.text.labelSmall?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: Space.s4),
            FilledButton(
              style: reject
                  ? FilledButton.styleFrom(
                      backgroundColor: AppColors.dangerSolid,
                      backgroundBuilder: plainButtonBackground,
                    )
                  : null,
              onPressed: _submit,
              child: Text(reject ? l10n.rejectOrder : l10n.saveChanges(widget.changes)),
            ),
          ],
        ),
      ),
    );
  }
}
