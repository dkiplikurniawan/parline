import 'package:parline/core/models/json_reader.dart';

enum PrimaryRisk { stockout, expiry, none }

class BranchSummary {
  const BranchSummary({
    required this.branchId,
    required this.name,
    required this.storeFormat,
    required this.cityLabel,
    required this.critical,
    required this.low,
    required this.overstock,
    required this.expiringSoonSkus,
    required this.stockoutRiskIdr,
    required this.expiryRiskIdr,
    required this.primaryRisk,
    required this.openPoDrafts,
    required this.lastCountAt,
  });

  factory BranchSummary.fromJson(JsonReader r) {
    final exceptions = r.object('exceptions');
    final risk = r.object('risk');
    return BranchSummary(
      branchId: r.string('branch_id'),
      name: r.string('name'),
      storeFormat: r.string('store_format'),
      cityLabel: r.string('city_label'),
      critical: exceptions.integer('critical'),
      low: exceptions.integer('low'),
      overstock: exceptions.integer('overstock'),
      expiringSoonSkus: exceptions.integer('expiring_soon_skus'),
      stockoutRiskIdr: risk.integer('stockout_risk_idr'),
      expiryRiskIdr: risk.integer('expiry_risk_idr'),
      primaryRisk: risk.oneOf('primary_risk', {
        'stockout': PrimaryRisk.stockout,
        'expiry': PrimaryRisk.expiry,
        'none': PrimaryRisk.none,
      }),
      openPoDrafts: r.integer('open_po_drafts'),
      lastCountAt: r.dateTimeOrNull('last_count_at'),
    );
  }

  final String branchId;
  final String name;
  final String storeFormat;
  final String cityLabel;
  final int critical;
  final int low;
  final int overstock;
  final int expiringSoonSkus;
  final int stockoutRiskIdr;
  final int expiryRiskIdr;
  final PrimaryRisk primaryRisk;
  final int openPoDrafts;
  final DateTime? lastCountAt;

  int get moneyAtRisk => stockoutRiskIdr > expiryRiskIdr ? stockoutRiskIdr : expiryRiskIdr;
}

class BranchList {
  const BranchList({required this.asOf, required this.items});

  factory BranchList.fromJson(JsonReader r) =>
      BranchList(asOf: r.date('as_of'), items: r.list('items', BranchSummary.fromJson));

  final DateTime asOf;
  final List<BranchSummary> items;
}
