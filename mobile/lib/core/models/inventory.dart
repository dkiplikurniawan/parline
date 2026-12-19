import 'package:parline/core/models/json_reader.dart';

enum InventoryStatus { critical, low, overstock, healthy }

const inventoryStatuses = {
  'critical': InventoryStatus.critical,
  'low': InventoryStatus.low,
  'overstock': InventoryStatus.overstock,
  'healthy': InventoryStatus.healthy,
};

/// Precedence used for "most urgent" sorting (API_CONTRACT §2.1).
const statusRank = {
  InventoryStatus.critical: 0,
  InventoryStatus.low: 1,
  InventoryStatus.overstock: 2,
  InventoryStatus.healthy: 3,
};

class InventoryItem {
  const InventoryItem({
    required this.skuId,
    required this.name,
    required this.category,
    required this.unit,
    required this.barcode,
    required this.isPerishable,
    required this.shelfLifeDays,
    required this.leadTimeDays,
    required this.minOrderQty,
    required this.onHandQty,
    required this.onOrderQty,
    required this.version,
    required this.status,
    required this.statusReasonCode,
    required this.daysOfCover,
    required this.avgDailyDemandP50,
    required this.earliestExpiryDate,
    required this.expiringSoonQty,
    required this.lastCountedAt,
    required this.updatedAt,
  });

  factory InventoryItem.fromJson(JsonReader r) => InventoryItem(
    skuId: r.string('sku_id'),
    name: r.string('name'),
    category: r.string('category'),
    unit: r.string('unit'),
    barcode: r.string('barcode'),
    isPerishable: r.boolean('is_perishable'),
    shelfLifeDays: r.integer('shelf_life_days'),
    leadTimeDays: r.integer('lead_time_days'),
    minOrderQty: r.integer('min_order_qty'),
    onHandQty: r.integer('on_hand_qty'),
    onOrderQty: r.integer('on_order_qty'),
    version: r.integer('version'),
    status: r.oneOf('status', inventoryStatuses),
    statusReasonCode: r.string('status_reason_code'),
    daysOfCover: r.number('days_of_cover'),
    avgDailyDemandP50: r.number('avg_daily_demand_p50'),
    earliestExpiryDate: r.dateOrNull('earliest_expiry_date'),
    expiringSoonQty: r.integer('expiring_soon_qty'),
    lastCountedAt: r.dateTimeOrNull('last_counted_at'),
    updatedAt: r.dateTime('updated_at'),
  );

  final String skuId;
  final String name;
  final String category;
  final String unit;
  final String barcode;
  final bool isPerishable;
  final int shelfLifeDays;
  final int leadTimeDays;
  final int minOrderQty;
  final int onHandQty;
  final int onOrderQty;
  final int version;
  final InventoryStatus status;
  final String statusReasonCode;
  final double daysOfCover;
  final double avgDailyDemandP50;
  final DateTime? earliestExpiryDate;
  final int expiringSoonQty;
  final DateTime? lastCountedAt;
  final DateTime updatedAt;

  /// Expiry-driven overstock is labelled "Expiry risk" in the UI (API_CONTRACT §2.1).
  bool get isExpiryRisk =>
      statusReasonCode == 'SELL_THROUGH_EXCEEDS_SHELF_LIFE' || statusReasonCode == 'EXPIRING_SOON';
}

class InventoryPage {
  const InventoryPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.hasNext,
    required this.branchId,
    required this.asOf,
    required this.statusCounts,
    required this.demandSource,
  });

  factory InventoryPage.fromJson(JsonReader r) {
    final meta = r.object('meta');
    final counts = meta.object('status_counts');
    return InventoryPage(
      items: r.list('items', InventoryItem.fromJson),
      page: r.integer('page'),
      pageSize: r.integer('page_size'),
      total: r.integer('total'),
      hasNext: r.boolean('has_next'),
      branchId: meta.string('branch_id'),
      asOf: meta.date('as_of'),
      statusCounts: {
        for (final entry in inventoryStatuses.entries) entry.value: counts.integer(entry.key),
      },
      demandSource: meta.string('demand_source'),
    );
  }

  final List<InventoryItem> items;
  final int page;
  final int pageSize;
  final int total;
  final bool hasNext;
  final String branchId;
  final DateTime asOf;
  final Map<InventoryStatus, int> statusCounts;
  final String demandSource;
}
