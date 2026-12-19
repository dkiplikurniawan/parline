import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/features/inventory/inventory_filter.dart';
import 'package:parline/features/shell/staff_shell.dart';
import 'package:parline/features/stock_count/count_sheet.dart';

/// S07: EAN-13 scanner with a permanent "Search instead" fallback. Lookups use the branch
/// inventory already on the phone, so scanning also works offline.
class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key});

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.ean13],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _handling = false;

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  void _searchInstead([String query = '']) {
    ref.read(inventoryFilterProvider.notifier).search(query);
    ref.read(staffTabProvider.notifier).select(StaffTab.inventory);
    Navigator.of(context).pop();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final code = capture.barcodes.map((b) => b.rawValue).nonNulls.firstOrNull;
    if (code == null || _handling) return;
    _handling = true;
    await HapticFeedback.mediumImpact();
    final branchId = ref.read(currentUserProvider)!.branchId!;
    final inventory = await ref.read(inventoryProvider(branchId).future);
    final item = inventory.data.items.where((i) => i.barcode == code).firstOrNull;
    if (!mounted) return;
    final l10n = context.l10n;
    if (item == null) {
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => Padding(
          padding: const EdgeInsets.fromLTRB(Space.s4, 0, Space.s4, Space.s6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.unknownBarcode(code), style: context.text.titleMedium),
              const SizedBox(height: Space.s4),
              FilledButton(
                onPressed: () {
                  Navigator.of(sheet).pop();
                  _searchInstead();
                },
                child: Text(l10n.searchByName),
              ),
            ],
          ),
        ),
      );
      _handling = false;
      return;
    }
    if (inventory.fromCache) context.showSnack(l10n.matchedFromCache);
    await _controller.stop();
    if (!mounted) return;
    await showCountSheet(context, ref, item);
    if (mounted) {
      _handling = false;
      await _controller.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(l10n.scanBarcode),
        actions: [
          IconButton(
            tooltip: l10n.torch,
            icon: const Icon(Icons.flashlight_on_outlined),
            onPressed: () => unawaited(_controller.toggleTorch()),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final window = Rect.fromCenter(
                  center: constraints.biggest.center(Offset.zero),
                  width: 280,
                  height: 160,
                );
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    MobileScanner(
                      controller: _controller,
                      scanWindow: window,
                      onDetect: (capture) => unawaited(_onDetect(capture)),
                      placeholderBuilder: (context) => Center(
                        child: Text(
                          l10n.startingCamera,
                          style: const TextStyle(color: AppColors.textOnBrand),
                        ),
                      ),
                      errorBuilder: (context, error) => _CameraUnavailable(
                        message: error.errorCode == MobileScannerErrorCode.permissionDenied
                            ? l10n.cameraDenied
                            : l10n.cameraUnavailable,
                        onSearch: _searchInstead,
                      ),
                    ),
                    Positioned.fromRect(
                      rect: window,
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.textOnBrand, width: 3),
                            borderRadius: BorderRadius.circular(Radii.md),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: Space.s4,
                      right: Space.s4,
                      top: window.bottom + Space.s4,
                      child: Text(
                        l10n.scanInstruction,
                        textAlign: TextAlign.center,
                        style: context.text.bodyLarge?.copyWith(color: AppColors.textOnBrand),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(Space.s4),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _searchInstead,
                  icon: const Icon(Icons.search),
                  label: Text(l10n.searchInstead),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraUnavailable extends StatelessWidget {
  const _CameraUnavailable({required this.message, required this.onSearch});

  final String message;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.bgPrimary,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(Space.s6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.no_photography_outlined, size: 40, color: AppColors.textSecondary),
            const SizedBox(height: Space.s4),
            Text(message, textAlign: TextAlign.center, style: context.text.bodyLarge),
            const SizedBox(height: Space.s4),
            FilledButton(onPressed: onSearch, child: Text(context.l10n.searchInstead)),
          ],
        ),
      ),
    ),
  );
}
