import 'package:flutter/material.dart';

import 'package:parline/core/format.dart';
import 'package:parline/core/models/inventory.dart';
import 'package:parline/core/models/purchase_order.dart';
import 'package:parline/core/network/api_exception.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/l10n/app_localizations.dart';

extension AppContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  Formats get fmt => Formats(Localizations.localeOf(this).languageCode);

  TextTheme get text => Theme.of(this).textTheme;

  void showSnack(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), action: action, duration: const Duration(seconds: 5)),
      );
  }
}

/// Status shown for an inventory row: expiry-driven overstock is labelled "Expiry risk".
Tone inventoryTone(InventoryItem item) => switch (item.status) {
  InventoryStatus.critical => Tone.critical,
  InventoryStatus.low => Tone.low,
  InventoryStatus.overstock => item.isExpiryRisk ? Tone.expiry : Tone.overstock,
  InventoryStatus.healthy => Tone.healthy,
};

Tone statusTone(InventoryStatus status) => switch (status) {
  InventoryStatus.critical => Tone.critical,
  InventoryStatus.low => Tone.low,
  InventoryStatus.overstock => Tone.overstock,
  InventoryStatus.healthy => Tone.healthy,
};

String toneLabel(AppLocalizations l10n, Tone tone) => switch (tone) {
  Tone.critical => l10n.statusCritical,
  Tone.low => l10n.statusLow,
  Tone.healthy => l10n.statusHealthy,
  Tone.expiry => l10n.statusExpiry,
  Tone.overstock => l10n.statusOverstock,
  Tone.pending => l10n.statusPending,
  Tone.conflict => l10n.statusConflict,
  Tone.synced => l10n.statusSynced,
  Tone.failed => l10n.statusFailed,
  Tone.info => l10n.demoChip,
};

String statusReasonLabel(AppLocalizations l10n, String code) => switch (code) {
  'OUT_OF_STOCK' => l10n.reasonOutOfStock,
  'COVER_BELOW_LEAD_TIME' => l10n.reasonCoverBelowLeadTime,
  'COVER_BELOW_SAFETY' => l10n.reasonCoverBelowSafety,
  'SELL_THROUGH_EXCEEDS_SHELF_LIFE' => l10n.reasonSellThrough,
  'EXPIRING_SOON' => l10n.reasonExpiringSoon,
  'EXCESS_COVER' => l10n.reasonExcessCover,
  _ => l10n.reasonOk,
};

(Tone, String) poStatusBadge(AppLocalizations l10n, PoStatus status) => switch (status) {
  PoStatus.draft => (Tone.pending, l10n.statusDraft),
  PoStatus.approved => (Tone.synced, l10n.statusApproved),
  PoStatus.rejected => (Tone.critical, l10n.statusRejected),
};

/// User-facing text for a failure. Server messages are already localised (Accept-Language).
String errorText(AppLocalizations l10n, Object error) => switch (error) {
  ApiException(statusCode: 401) => l10n.errorSessionExpired,
  ApiException(:final message) => message,
  NetworkException() => l10n.errorNetwork,
  _ => l10n.errorGeneric,
};
