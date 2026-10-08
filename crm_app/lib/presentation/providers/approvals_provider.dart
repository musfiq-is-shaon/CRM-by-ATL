import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/friendly_error_message.dart';
import '../../data/models/approval_document.dart';
import '../../data/repositories/approvals_repository.dart';

class ApprovalsState {
  const ApprovalsState({
    this.quotes = const [],
    this.invoices = const [],
    this.bills = const [],
    this.purchaseOrders = const [],
    this.loadingKind,
    this.error,
    this.errorKind,
    this.actingId,
    this.loaded = const {},
  });

  final List<ApprovalDocument> quotes;
  final List<ApprovalDocument> invoices;
  final List<ApprovalDocument> bills;
  final List<ApprovalDocument> purchaseOrders;
  final ApprovalKind? loadingKind;
  final String? error;
  final ApprovalKind? errorKind;
  final String? actingId;
  final Set<ApprovalKind> loaded;

  List<ApprovalDocument> listFor(ApprovalKind kind) {
    return switch (kind) {
      ApprovalKind.quote => quotes,
      ApprovalKind.invoice => invoices,
      ApprovalKind.bill => bills,
      ApprovalKind.purchaseOrder => purchaseOrders,
    };
  }

  bool isLoading(ApprovalKind kind) => loadingKind == kind;

  ApprovalsState copyWith({
    List<ApprovalDocument>? quotes,
    List<ApprovalDocument>? invoices,
    List<ApprovalDocument>? bills,
    List<ApprovalDocument>? purchaseOrders,
    Object? loadingKind = _keep,
    Object? error = _keep,
    Object? errorKind = _keep,
    Object? actingId = _keep,
    Set<ApprovalKind>? loaded,
  }) {
    return ApprovalsState(
      quotes: quotes ?? this.quotes,
      invoices: invoices ?? this.invoices,
      bills: bills ?? this.bills,
      purchaseOrders: purchaseOrders ?? this.purchaseOrders,
      loadingKind: loadingKind == _keep
          ? this.loadingKind
          : loadingKind as ApprovalKind?,
      error: error == _keep ? this.error : error as String?,
      errorKind: errorKind == _keep ? this.errorKind : errorKind as ApprovalKind?,
      actingId: actingId == _keep ? this.actingId : actingId as String?,
      loaded: loaded ?? this.loaded,
    );
  }

  ApprovalsState put(ApprovalKind kind, List<ApprovalDocument> items) {
    return switch (kind) {
      ApprovalKind.quote => copyWith(quotes: items),
      ApprovalKind.invoice => copyWith(invoices: items),
      ApprovalKind.bill => copyWith(bills: items),
      ApprovalKind.purchaseOrder => copyWith(purchaseOrders: items),
    };
  }
}

const _keep = Object();

class ApprovalsNotifier extends StateNotifier<ApprovalsState> {
  ApprovalsNotifier(this._repo) : super(const ApprovalsState());

  final ApprovalsRepository _repo;

  void clearError() {
    if (state.error == null) return;
    state = state.copyWith(error: null);
  }

  Future<void> load(ApprovalKind kind) async {
    state = state.copyWith(
      loadingKind: kind,
      error: null,
      errorKind: null,
    );
    try {
      final items = await _repo.list(kind);
      state = state.put(kind, items).copyWith(
            loadingKind: null,
            loaded: {...state.loaded, kind},
          );
    } catch (e) {
      state = state.copyWith(
        loadingKind: null,
        error: friendlyErrorMessage(e),
        errorKind: kind,
        loaded: {...state.loaded, kind},
      );
    }
  }

  Future<void> approve(ApprovalDocument doc) async {
    state = state.copyWith(actingId: doc.id, error: null, errorKind: null);
    try {
      await _repo.approve(doc.kind, doc.id);
      final items = await _repo.list(doc.kind);
      state = state.put(doc.kind, items).copyWith(actingId: null);
    } catch (e) {
      state = state.copyWith(
        actingId: null,
        error: friendlyErrorMessage(e),
        errorKind: doc.kind,
      );
    }
  }

  Future<void> reject(ApprovalDocument doc, {String? reason}) async {
    state = state.copyWith(actingId: doc.id, error: null, errorKind: null);
    try {
      await _repo.reject(doc.kind, doc.id, reason: reason);
      final items = await _repo.list(doc.kind);
      state = state.put(doc.kind, items).copyWith(actingId: null);
    } catch (e) {
      state = state.copyWith(
        actingId: null,
        error: friendlyErrorMessage(e),
        errorKind: doc.kind,
      );
    }
  }
}

final approvalsProvider =
    StateNotifierProvider<ApprovalsNotifier, ApprovalsState>((ref) {
  return ApprovalsNotifier(ref.watch(approvalsRepositoryProvider));
});

typedef ApprovalDetailKey = ({ApprovalKind kind, String id});

final approvalDetailProvider = FutureProvider.autoDispose
    .family<ApprovalDocument, ApprovalDetailKey>((ref, key) {
  return ref.watch(approvalsRepositoryProvider).getById(key.kind, key.id);
});
