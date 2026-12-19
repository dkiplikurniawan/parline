import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:parline/core/theme/app_theme.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';

const maxCountQty = 9999;

/// Parses a count; null when it is not a whole number from 0 to [maxCountQty].
int? parseQty(String text) {
  final value = int.tryParse(text.trim());
  return value == null || value < 0 || value > maxCountQty ? null : value;
}

/// Large centred quantity with 56 dp − / + buttons; long-press repeats (UX_SPEC §7 QtyInput).
class QtyInput extends StatefulWidget {
  const QtyInput({
    required this.controller,
    required this.label,
    this.compact = false,
    this.errorText,
    this.helperText,
    this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final bool compact;
  final String? errorText;
  final String? helperText;
  final ValueChanged<String>? onChanged;

  @override
  State<QtyInput> createState() => _QtyInputState();
}

class _QtyInputState extends State<QtyInput> {
  Timer? _repeat;

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  void _step(int delta) {
    final current = int.tryParse(widget.controller.text.trim()) ?? 0;
    final next = (current + delta).clamp(0, maxCountQty);
    widget.controller.text = '$next';
    widget.onChanged?.call(widget.controller.text);
  }

  void _startRepeat(int delta) {
    _repeat?.cancel();
    _repeat = Timer.periodic(const Duration(milliseconds: 90), (_) => _step(delta));
  }

  void _stopRepeat() {
    _repeat?.cancel();
    _repeat = null;
  }

  Widget _button(IconData icon, String tooltip, int delta) {
    final size = widget.compact ? minTouchTarget : 56.0;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onLongPressStart: (_) => _startRepeat(delta),
        onLongPressEnd: (_) => _stopRepeat(),
        onLongPressCancel: _stopRepeat,
        child: SizedBox(
          width: size,
          height: size,
          child: IconButton.filled(
            onPressed: () => _step(delta),
            icon: Icon(icon),
            style: IconButton.styleFrom(
              backgroundColor: AppColors.brandSubtle,
              foregroundColor: AppColors.brandSolid,
              side: const BorderSide(color: AppColors.brandBorder),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Semantics(
              button: true,
              label: l10n.decrease,
              child: _button(Icons.remove, l10n.decrease, -1),
            ),
            const SizedBox(width: Space.s3),
            Expanded(
              child: TextField(
                controller: widget.controller,
                onChanged: widget.onChanged,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(5),
                ],
                textAlign: TextAlign.center,
                style: widget.compact ? NumericStyles.md : NumericStyles.xl,
                decoration: InputDecoration(
                  labelText: widget.label,
                  errorText: widget.errorText,
                  helperText: widget.helperText,
                  helperMaxLines: 2,
                  errorMaxLines: 2,
                ),
              ),
            ),
            const SizedBox(width: Space.s3),
            Semantics(
              button: true,
              label: l10n.increase,
              child: _button(Icons.add, l10n.increase, 1),
            ),
          ],
        ),
      ],
    );
  }
}
