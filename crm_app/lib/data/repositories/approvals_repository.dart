import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../models/approval_document.dart';

class ApprovalsRepository {
  ApprovalsRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<List<ApprovalDocument>> list(ApprovalKind kind) async {
    final response = await _api.get(_listPath(kind));
    final docs = _parseList(response.data, kind);
    if (kind != ApprovalKind.purchaseOrder) return docs;
    try {
      final info = await _api.get('${AppConstants.purchaseOrders}/approve-info');
      final queued = _parseList(info.data, kind, queuePending: true);
      return _mergePending(queued, docs);
    } catch (_) {
      return docs;
    }
  }

  /// Quotes linked to one company, including ones that are no longer pending.
  Future<List<ApprovalDocument>> quotesForCompany({
    required String companyId,
    String? companyName,
    Set<String> saleIds = const {},
  }) async {
    final response = await _api.get(AppConstants.rfqs);
    final docs = <ApprovalDocument>[];
    for (final json in _extractMaps(response.data)) {
      if (!_linkedToCompany(json, companyId, companyName, saleIds)) continue;
      final doc = ApprovalDocument.fromJson(json, ApprovalKind.quote);
      if (doc.id.isNotEmpty) docs.add(doc);
    }
    return docs;
  }

  Future<ApprovalDocument> getById(ApprovalKind kind, String id) async {
    final response = await _api.get(_detailPath(kind, id));
    final map = _unwrapOne(response.data);
    if (map.isEmpty) {
      throw StateError('This document has no details.');
    }
    return ApprovalDocument.fromJson(map, kind);
  }

  Future<void> approve(ApprovalKind kind, String id) async {
    await _api.post(_approvePath(kind, id), data: const <String, dynamic>{});
  }

  Future<void> reject(ApprovalKind kind, String id, {String? reason}) async {
    final data = kind == ApprovalKind.quote && reason != null
        ? <String, dynamic>{'reason': reason}
        : const <String, dynamic>{};
    await _api.post(_rejectPath(kind, id), data: data);
  }

  String _detailPath(ApprovalKind kind, String id) {
    return switch (kind) {
      ApprovalKind.quote => AppConstants.rfqById(id),
      ApprovalKind.invoice => AppConstants.accountInvoiceById(id),
      ApprovalKind.bill => AppConstants.accountBillById(id),
      ApprovalKind.purchaseOrder => AppConstants.purchaseOrderById(id),
    };
  }

  String _listPath(ApprovalKind kind) {
    return switch (kind) {
      ApprovalKind.quote => AppConstants.rfqs,
      ApprovalKind.invoice => AppConstants.accountInvoices,
      ApprovalKind.bill => AppConstants.accountBills,
      ApprovalKind.purchaseOrder => AppConstants.purchaseOrders,
    };
  }

  String _approvePath(ApprovalKind kind, String id) {
    return switch (kind) {
      ApprovalKind.quote => AppConstants.rfqApprove(id),
      ApprovalKind.invoice => AppConstants.accountInvoiceApprove(id),
      ApprovalKind.bill => AppConstants.accountBillApprove(id),
      ApprovalKind.purchaseOrder => AppConstants.purchaseOrderApprove(id),
    };
  }

  String _rejectPath(ApprovalKind kind, String id) {
    return switch (kind) {
      ApprovalKind.quote => AppConstants.rfqReject(id),
      ApprovalKind.invoice => AppConstants.accountInvoiceReject(id),
      ApprovalKind.bill => AppConstants.accountBillReject(id),
      ApprovalKind.purchaseOrder => AppConstants.purchaseOrderReject(id),
    };
  }

  List<ApprovalDocument> _parseList(
    dynamic raw,
    ApprovalKind kind, {
    bool queuePending = false,
  }) {
    return _extractMaps(raw, kind)
        .map(
          (json) => ApprovalDocument.fromJson(
            json,
            kind,
            queuePending: queuePending,
          ),
        )
        .where((doc) => doc.id.isNotEmpty && doc.isPending)
        .toList();
  }

  List<ApprovalDocument> _mergePending(
    List<ApprovalDocument> queued,
    List<ApprovalDocument> listed,
  ) {
    final byId = <String, ApprovalDocument>{};
    for (final doc in [...queued, ...listed]) {
      byId.putIfAbsent(doc.id, () => doc);
    }
    return byId.values.toList();
  }

  List<Map<String, dynamic>> _extractMaps(dynamic raw, [ApprovalKind? kind]) {
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    if (raw is! Map) return const [];
    final map = Map<String, dynamic>.from(raw);
    final keys = <String>[
      if (kind == ApprovalKind.purchaseOrder) ...const [
        'pendingPurchaseOrders',
        'pending_purchase_orders',
        'purchaseOrders',
        'purchase_orders',
        'orders',
        'pos',
      ],
      if (kind == ApprovalKind.quote) 'rfqs',
      if (kind == ApprovalKind.invoice) ...const [
        'invoices',
        'accountInvoices',
      ],
      if (kind == ApprovalKind.bill) ...const ['bills', 'accountBills'],
      'data',
      'items',
      'results',
      'records',
      'rows',
      'rfqs',
      'invoices',
      'bills',
      'purchaseOrders',
      'purchase_orders',
      'orders',
      'pending',
      'documents',
    ];
    final seen = <String>{};
    for (final key in keys) {
      if (!seen.add(key) || !map.containsKey(key)) continue;
      final nested = _extractMaps(map[key], kind);
      if (nested.isNotEmpty) return nested;
    }
    if (map.containsKey('id') ||
        map.containsKey('_id') ||
        map.containsKey('purchaseOrderId') ||
        map.containsKey('poId')) {
      return [map];
    }
    return const [];
  }

  Map<String, dynamic> _unwrapOne(dynamic raw) {
    if (raw is! Map) return const {};
    final map = Map<String, dynamic>.from(raw);
    if (map.containsKey('id') || map.containsKey('_id')) return map;
    for (final key in const [
      'data',
      'result',
      'record',
      'rfq',
      'invoice',
      'bill',
      'purchaseOrder',
      'purchase_order',
      'document',
    ]) {
      final value = map[key];
      if (value is Map) {
        final nested = _unwrapOne(value);
        if (nested.isNotEmpty) return nested;
      }
    }
    return map;
  }
}

bool _linkedToCompany(
  Map<String, dynamic> json,
  String companyId,
  String? companyName,
  Set<String> saleIds,
) {
  final sale = json['sale'];
  final salesId = json['salesId']?.toString() ??
      json['saleId']?.toString() ??
      (sale is Map ? (sale['id'] ?? sale['_id'])?.toString() : null);
  if (salesId != null && salesId.isNotEmpty && saleIds.contains(salesId)) {
    return true;
  }
  final ids = <String>[
    json['companyId']?.toString() ?? '',
    json['customerId']?.toString() ?? '',
  ];
  final company = json['company'] ?? json['customer'];
  if (company is Map) {
    ids.add((company['id'] ?? company['_id'])?.toString() ?? '');
  } else if (company != null) {
    ids.add(company.toString());
  }
  if (sale is Map) {
    final saleCompany = sale['company'];
    ids.add(sale['companyId']?.toString() ?? '');
    if (saleCompany is Map) {
      ids.add((saleCompany['id'] ?? saleCompany['_id'])?.toString() ?? '');
    }
  }
  if (ids.any((id) => id.isNotEmpty && id == companyId)) return true;
  final wanted = companyName?.trim().toLowerCase() ?? '';
  if (wanted.isEmpty) return false;
  final names = <String>[
    json['companyName']?.toString() ?? '',
    json['customerName']?.toString() ?? '',
    json['clientName']?.toString() ?? '',
    json['partyName']?.toString() ?? '',
  ];
  if (company is Map) {
    names.add(company['name']?.toString() ?? '');
  }
  if (sale is Map && sale['company'] is Map) {
    names.add((sale['company'] as Map)['name']?.toString() ?? '');
  }
  return names.any((name) => name.trim().toLowerCase() == wanted);
}

final approvalsRepositoryProvider = Provider<ApprovalsRepository>((ref) {
  return ApprovalsRepository(apiClient: ref.watch(apiClientProvider));
});
