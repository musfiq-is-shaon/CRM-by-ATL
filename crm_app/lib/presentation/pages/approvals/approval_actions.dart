import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/approval_document.dart';
import '../../providers/approvals_provider.dart';
import '../../widgets/ops/ops.dart';

Future<bool> approveApprovalDocument(
  BuildContext context,
  WidgetRef ref,
  ApprovalDocument document,
) async {
  final ok = await showOpsConfirmDialog(
    context: context,
    title: 'Approve this document?',
    message: document.number.isNotEmpty ? document.number : document.id,
    confirmLabel: 'Approve',
  );
  if (ok != true || !context.mounted) return false;
  await ref.read(approvalsProvider.notifier).approve(document);
  return _decisionSucceeded(ref, document);
}

Future<bool> rejectApprovalDocument(
  BuildContext context,
  WidgetRef ref,
  ApprovalDocument document,
) async {
  if (document.kind == ApprovalKind.quote) {
    final reason = await _askQuoteReason(context);
    if (reason == null || !context.mounted) return false;
    await ref.read(approvalsProvider.notifier).reject(
          document,
          reason: reason,
        );
    return _decisionSucceeded(ref, document);
  }
  final ok = await showOpsConfirmDialog(
    context: context,
    title: 'Reject this document?',
    message: document.number.isNotEmpty ? document.number : document.id,
    confirmLabel: 'Reject',
    isDestructive: true,
  );
  if (ok != true || !context.mounted) return false;
  await ref.read(approvalsProvider.notifier).reject(document);
  return _decisionSucceeded(ref, document);
}

bool _decisionSucceeded(WidgetRef ref, ApprovalDocument document) {
  final state = ref.read(approvalsProvider);
  return state.error == null || state.errorKind != document.kind;
}

Future<String?> _askQuoteReason(BuildContext context) async {
  final controller = TextEditingController();
  final ok = await showOpsConfirmDialog(
    context: context,
    title: 'Reject this quote?',
    confirmLabel: 'Reject',
    isDestructive: true,
    content: TextField(
      scrollPadding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
      ),
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      controller: controller,
      autofocus: true,
      minLines: 2,
      maxLines: 4,
      decoration: const InputDecoration(
        labelText: 'Reason',
        hintText: 'Why is this quote being rejected?',
      ),
    ),
  );
  final reason = controller.text.trim();
  controller.dispose();
  if (ok != true) return null;
  if (reason.isEmpty) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A reason is required.')),
      );
    }
    return null;
  }
  return reason;
}
