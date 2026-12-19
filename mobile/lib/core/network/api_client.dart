import 'package:dio/dio.dart';
import 'package:parline/core/models/analytics.dart';
import 'package:parline/core/models/auth.dart';
import 'package:parline/core/models/branch.dart';
import 'package:parline/core/models/inventory.dart';
import 'package:parline/core/models/json_reader.dart';
import 'package:parline/core/models/purchase_order.dart';
import 'package:parline/core/models/recommendation.dart';
import 'package:parline/core/models/stock_count.dart';
import 'package:parline/core/network/api_exception.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// Adds the bearer token, `Accept-Language` and `X-Request-ID` to every request.
class ApiHeadersInterceptor extends Interceptor {
  ApiHeadersInterceptor({required this.token, required this.language});

  final String? Function() token;
  final String Function() language;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['Accept-Language'] = language();
    options.headers['X-Request-ID'] = 'm-${_uuid.v4()}';
    final bearer = token();
    if (bearer != null) options.headers['Authorization'] = 'Bearer $bearer';
    handler.next(options);
  }
}

/// Typed client for the ParLine API (docs/API_CONTRACT.md). Responses are parsed by the
/// strict DTOs, so a contract drift fails loudly instead of rendering wrong numbers.
class RestockApi {
  RestockApi(this.dio, {this.onUnauthorized});

  final Dio dio;

  /// Called when a signed-in request answers 401 (expired or revoked session).
  final void Function()? onUnauthorized;

  Future<Json> getJson(String path, {Map<String, Object?>? query}) =>
      _send(path, () => dio.get<Object?>(path, queryParameters: query));

  Future<Json> postJson(String path, Object? body) =>
      _send(path, () => dio.post<Object?>(path, data: body));

  Future<Json> _send(String path, Future<Response<Object?>> Function() request) async {
    final Response<Object?> response;
    try {
      response = await request();
    } on DioException catch (error) {
      final mapped = mapDioException(error);
      if (mapped is ApiException && mapped.statusCode == 401 && path != loginPath) {
        onUnauthorized?.call();
      }
      throw mapped;
    }
    final data = response.data;
    if (data is Map<String, Object?>) return data;
    throw const NetworkException('The server response was not a JSON object');
  }

  Future<LoginResult> login(String username, String password) async => LoginResult.fromJson(
    JsonReader(await postJson(loginPath, {'username': username, 'password': password})),
  );

  Future<UserProfile> me() async =>
      UserProfile.fromJson(JsonReader(await getJson('/api/v1/auth/me')));

  static const loginPath = '/api/v1/auth/login';
  static const branchesPath = '/api/v1/branches';

  static String inventoryPath(String branchId) => '/api/v1/branches/$branchId/inventory';

  static const recommendationsPath = '/api/v1/forecasts/recommendations';
  static const purchaseOrdersPath = '/api/v1/purchase-orders';
  static const kpisPath = '/api/v1/analytics/kpis';

  Future<StockCountBatchResponse> uploadCounts(
    List<StockCountEventDto> events, {
    String? deviceId,
  }) async => StockCountBatchResponse.fromJson(
    JsonReader(
      await postJson('/api/v1/stock-counts/batch', {
        'device_id': deviceId,
        'events': [for (final event in events) event.toJson()],
      }),
    ),
  );

  Future<PurchaseOrderDetail> createPurchaseOrder(String branchId) async =>
      PurchaseOrderDetail.fromJson(
        JsonReader(await postJson(purchaseOrdersPath, {'branch_id': branchId})),
      );

  Future<PurchaseOrderDetail> decide(int poId, DecisionRequest request) async =>
      PurchaseOrderDetail.fromJson(
        JsonReader(await postJson('$purchaseOrdersPath/$poId/decision', request.toJson())),
      );

  Future<HealthResponse> health() async =>
      HealthResponse.fromJson(JsonReader(await getJson('/health')));

  static BranchList parseBranches(Json json) => BranchList.fromJson(JsonReader(json));

  static InventoryPage parseInventory(Json json) => InventoryPage.fromJson(JsonReader(json));

  static RecommendationsResponse parseRecommendations(Json json) =>
      RecommendationsResponse.fromJson(JsonReader(json));

  static PurchaseOrderPage parsePurchaseOrders(Json json) =>
      PurchaseOrderPage.fromJson(JsonReader(json));

  static PurchaseOrderDetail parsePurchaseOrder(Json json) =>
      PurchaseOrderDetail.fromJson(JsonReader(json));

  static KpiResponse parseKpis(Json json) => KpiResponse.fromJson(JsonReader(json));
}
