import 'package:parline/core/models/json_reader.dart';

class Provenance {
  const Provenance({
    required this.isSimulated,
    required this.datasetId,
    required this.generator,
    required this.randomSeed,
    required this.historyStartDate,
    required this.historyEndDate,
    required this.businessAsOfDate,
    required this.disclaimer,
  });

  factory Provenance.fromJson(JsonReader r) => Provenance(
    isSimulated: r.boolean('is_simulated'),
    datasetId: r.string('dataset_id'),
    generator: r.string('generator'),
    randomSeed: r.integer('random_seed'),
    historyStartDate: r.date('history_start_date'),
    historyEndDate: r.date('history_end_date'),
    businessAsOfDate: r.date('business_as_of_date'),
    disclaimer: r.string('disclaimer'),
  );

  final bool isSimulated;
  final String datasetId;
  final String generator;
  final int randomSeed;
  final DateTime historyStartDate;
  final DateTime historyEndDate;
  final DateTime businessAsOfDate;
  final String disclaimer;
}

class Operations {
  const Operations({
    required this.revenueIdr,
    required this.stockoutRatePct,
    required this.estimatedLostSalesIdr,
    required this.wasteCostIdr,
    required this.wasteRatePct,
  });

  factory Operations.fromJson(JsonReader r) => Operations(
    revenueIdr: r.integer('revenue_idr'),
    stockoutRatePct: r.number('stockout_rate_pct'),
    estimatedLostSalesIdr: r.integer('estimated_lost_sales_idr'),
    wasteCostIdr: r.integer('waste_cost_idr'),
    wasteRatePct: r.numberOrNull('waste_rate_pct'),
  );

  final int revenueIdr;
  final double stockoutRatePct;
  final int estimatedLostSalesIdr;
  final int wasteCostIdr;
  final double? wasteRatePct;
}

class BranchKpi {
  const BranchKpi({
    required this.branchId,
    required this.stockoutRatePct,
    required this.estimatedLostSalesIdr,
    required this.wasteCostIdr,
  });

  factory BranchKpi.fromJson(JsonReader r) => BranchKpi(
    branchId: r.string('branch_id'),
    stockoutRatePct: r.number('stockout_rate_pct'),
    estimatedLostSalesIdr: r.integer('estimated_lost_sales_idr'),
    wasteCostIdr: r.integer('waste_cost_idr'),
  );

  final String branchId;
  final double stockoutRatePct;
  final int estimatedLostSalesIdr;
  final int wasteCostIdr;
}

class ModelAccuracy {
  const ModelAccuracy({
    required this.modelName,
    required this.mase,
    required this.wapePct,
    required this.pinballP90,
    required this.coverageP90Pct,
    required this.intervalCoverageP10P90Pct,
    required this.stockoutCostIdr,
    required this.wasteCostIdr,
    required this.totalCostIdr,
  });

  factory ModelAccuracy.fromJson(JsonReader r) {
    final cost = r.object('business_cost_idr');
    return ModelAccuracy(
      modelName: r.string('model_name'),
      mase: r.number('mase'),
      wapePct: r.number('wape_pct'),
      pinballP90: r.number('pinball_p90'),
      coverageP90Pct: r.number('coverage_p90_pct'),
      intervalCoverageP10P90Pct: r.number('interval_coverage_p10_p90_pct'),
      stockoutCostIdr: cost.integer('stockout'),
      wasteCostIdr: cost.integer('waste'),
      totalCostIdr: cost.integer('total'),
    );
  }

  final String modelName;
  final double mase;
  final double wapePct;
  final double pinballP90;
  final double coverageP90Pct;
  final double intervalCoverageP10P90Pct;
  final int stockoutCostIdr;
  final int wasteCostIdr;
  final int totalCostIdr;
}

class ModelAccuracyBlock {
  const ModelAccuracyBlock({
    required this.source,
    required this.generatedAt,
    required this.isSimulated,
    required this.models,
  });

  factory ModelAccuracyBlock.fromJson(JsonReader r) => ModelAccuracyBlock(
    source: r.string('source'),
    generatedAt: r.string('generated_at'),
    isSimulated: r.boolean('is_simulated'),
    models: r.list('models', ModelAccuracy.fromJson),
  );

  final String source;
  final String generatedAt;
  final bool isSimulated;
  final List<ModelAccuracy> models;
}

class KpiResponse {
  const KpiResponse({
    required this.provenance,
    required this.windowStart,
    required this.windowEnd,
    required this.windowDays,
    required this.windowBranchId,
    required this.operations,
    required this.byBranch,
    required this.modelAccuracy,
    required this.modelAccuracyAvailable,
  });

  factory KpiResponse.fromJson(JsonReader r) {
    final window = r.object('window');
    return KpiResponse(
      provenance: Provenance.fromJson(r.object('provenance')),
      windowStart: window.date('start_date'),
      windowEnd: window.date('end_date'),
      windowDays: window.integer('days'),
      windowBranchId: window.stringOrNull('branch_id'),
      operations: Operations.fromJson(r.object('operations')),
      byBranch: r.list('by_branch', BranchKpi.fromJson),
      modelAccuracy: r.objectOrNull('model_accuracy') == null
          ? null
          : ModelAccuracyBlock.fromJson(r.object('model_accuracy')),
      modelAccuracyAvailable: r.oneOf('model_accuracy_status', const {
        'ok': true,
        'unavailable': false,
      }),
    );
  }

  final Provenance provenance;
  final DateTime windowStart;
  final DateTime windowEnd;
  final int windowDays;
  final String? windowBranchId;
  final Operations operations;
  final List<BranchKpi> byBranch;
  final ModelAccuracyBlock? modelAccuracy;
  final bool modelAccuracyAvailable;
}

class HealthResponse {
  const HealthResponse({
    required this.status,
    required this.version,
    required this.databaseOk,
    required this.isSimulated,
  });

  factory HealthResponse.fromJson(JsonReader r) {
    final data = r.objectOrNull('data');
    r.objectOrNull('artifacts');
    return HealthResponse(
      status: r.oneOf('status', const {
        'ok': 'ok',
        'degraded': 'degraded',
        'unavailable': 'unavailable',
      }),
      version: r.string('version'),
      databaseOk: r.oneOf('database', const {'ok': true, 'unavailable': false}),
      isSimulated: data?.boolean('is_simulated') ?? true,
    );
  }

  final String status;
  final String version;
  final bool databaseOk;
  final bool isSimulated;
}

/// The error envelope of API_CONTRACT §1.1.
class ApiErrorBody {
  const ApiErrorBody({
    required this.code,
    required this.message,
    required this.details,
    required this.requestId,
  });

  factory ApiErrorBody.fromJson(JsonReader r) {
    final error = r.object('error');
    return ApiErrorBody(
      code: error.string('code'),
      message: error.string('message'),
      details: error.list('details', (d) => d.json),
      requestId: error.string('request_id'),
    );
  }

  final String code;
  final String message;
  final List<Json> details;
  final String requestId;
}
