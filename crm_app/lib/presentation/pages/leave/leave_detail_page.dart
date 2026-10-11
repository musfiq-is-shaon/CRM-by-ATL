import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../data/models/leave_model.dart';
import '../../../data/repositories/leave_repository.dart';
import '../../providers/auth_provider.dart';
import '../../providers/rbac_provider.dart' show leaveManagementElevatedProvider;
import '../../providers/leave_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/error_widget.dart' as app_widgets;
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/status_badge.dart';
import 'leave_edit_page.dart';
import '../../../core/theme/app_page_transitions.dart';

class LeaveDetailPage extends ConsumerStatefulWidget {
  const LeaveDetailPage({super.key, required this.leaveId});

  final String leaveId;

  @override
  ConsumerState<LeaveDetailPage> createState() => _LeaveDetailPageState();
}

class _LeaveDetailPageState extends ConsumerState<LeaveDetailPage> {
  LeaveEntry? _entry;
  bool _loading = true;
  String? _loadError;

  static final _dateFmt = DateFormat('MMM d, y');
  static final _appliedFmt = DateFormat("MMM d, y 'at' h:mm a");

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final repo = ref.read(leaveRepositoryProvider);
      final e = await repo.getLeaveById(widget.leaveId);
      if (mounted) {
        setState(() {
          _entry = e;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  Future<void> _onApprove() async {
    final ok = await showOpsConfirmDialog(
      context: context,
      title: 'Approve leave',
      message: 'Approve this leave request?',
      confirmLabel: 'Approve',
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(leaveProvider.notifier).approveLeave(widget.leaveId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Leave approved')),
        );
        await _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _onReject() async {
    final controller = TextEditingController();
    final submitted = await showBlurDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject leave'),
        content: TextField(
          scrollPadding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
          ),
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Reason',
            hintText: 'Why is this request rejected?',
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    final reason = controller.text.trim();
    controller.dispose();
    if (submitted != true || !mounted) return;
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a rejection reason')),
      );
      return;
    }
    try {
      await ref.read(leaveProvider.notifier).rejectLeave(widget.leaveId, reason);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Leave rejected')),
        );
        await _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  String? _durationSubtitle(LeaveEntry entry) {
    final mode = LeaveApplyDurationMode.fromApiValue(entry.durationType);
    final isHalf = mode == LeaveApplyDurationMode.halfDay || entry.isHalfDay == true;
    if (!isHalf) return null;
    final part = LeaveHalfDayPart.fromApiValue(entry.halfDayPart);
    if (part != null) return part.label;
    final raw = entry.halfDayPart?.replaceAll('_', ' ').trim();
    if (raw == null || raw.isEmpty) return null;
    return raw.split(' ').map((w) {
      if (w.isEmpty) return w;
      return '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}';
    }).join(' ');
  }

  String _dateLine(LeaveEntry entry) {
    final a = entry.startDate;
    final b = entry.endDate;
    if (a == null && b == null) return '—';
    if (a != null && b != null && a != b) {
      return '${_dateFmt.format(a)} – ${_dateFmt.format(b)}';
    }
    final d = a ?? b;
    return d != null ? _dateFmt.format(d) : '—';
  }

  String _leaveDaysLine(LeaveEntry entry) {
    final n = entry.workingDays ?? entry.totalDays;
    if (n == null) return '—';
    final d = n.toDouble();
    if (d == 0.5) return '0.5day';
    if (d == 1) return '1day';
    if (d == d.roundToDouble()) return '${d.round()}days';
    return '${n}day';
  }

  String _appliedOnLine(LeaveEntry entry) {
    final t = entry.createdAt ?? entry.updatedAt;
    if (t == null) return '—';
    return _appliedFmt.format(t.toLocal());
  }

  Future<void> _openLeaveAttachment(LeaveEntry entry) async {
    final target = (entry.attachmentUrl ?? '').trim();
    if (target.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No attachment available.')),
      );
      return;
    }

    if (target.startsWith('data:image/')) {
      final comma = target.indexOf(',');
      if (comma > 0) {
        try {
          final bytes = UriData.parse(target).contentAsBytes();
          if (!mounted) return;
          await showBlurDialog<void>(
            context: context,
            builder: (ctx) => Dialog(
              child: InteractiveViewer(
                maxScale: 4,
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
          );
          return;
        } catch (_) {}
      }
    }

    final uri = Uri.tryParse(target);
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open this attachment.')),
    );
  }

  Future<void> _downloadLeaveAttachment(LeaveEntry entry) async {
    final target = (entry.attachmentUrl ?? '').trim();
    if (target.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No attachment available.')),
      );
      return;
    }
    if (target.startsWith('data:')) {
      try {
        final uriData = UriData.parse(target);
        final bytes = uriData.contentAsBytes();
        final ext = switch (uriData.mimeType) {
          'application/pdf' => 'pdf',
          'image/jpeg' => 'jpg',
          'image/png' => 'png',
          'image/svg+xml' => 'svg',
          _ => 'bin',
        };
        final suggestedName =
            (entry.attachmentFileName?.trim().isNotEmpty ?? false)
                ? entry.attachmentFileName!.trim()
                : 'leave_attachment.$ext';
        final savePath = await FilePicker.platform.saveFile(
          dialogTitle: 'Save attachment',
          fileName: suggestedName,
          bytes: bytes,
        );
        if (!mounted) return;
        if (savePath != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Attachment saved to $savePath')),
          );
        }
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save this attachment.')),
        );
      }
      return;
    }
    final uri = Uri.tryParse(target);
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not start attachment download.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final borderColor = AppThemeColors.borderColor(context);
    final scope = ref.watch(leaveProvider.select((s) => s.scope));
    final currentUserId = ref.watch(currentUserIdProvider);
    final leaveElevated = ref.watch(leaveManagementElevatedProvider);
    final isReporting =
        ref.watch(leaveProvider.select((s) => s.reportingInfo?.isReportingManager ?? false));
    final onHero = AppColors.onWash(Theme.of(context).brightness);
    final entry = _entry;
    final isOwnLeave = entry != null &&
        currentUserId != null &&
        (entry.userId == null || entry.userId == currentUserId);
    final canEdit = entry != null && entry.isPending && isOwnLeave;
    final showApproveReject = entry != null &&
        entry.isPending &&
        !isOwnLeave &&
        ((scope == LeaveListScope.team && (isReporting || leaveElevated)) ||
            (scope == LeaveListScope.all && leaveElevated));

    return OpsModuleScaffold(
      atmosphere: ModuleKind.leave,
      title: 'Leave Request Details',
      heroLeading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back, color: onHero),
        onPressed: () => Navigator.pop(context),
      ),
      heroTrailing: (!_loading && _entry != null)
          ? IconButton(
              tooltip: 'Refresh',
              icon: Icon(Icons.refresh, color: onHero),
              onPressed: _load,
            )
          : null,
      bottomNavigationBar: (!_loading && entry != null && (canEdit || showApproveReject))
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: canEdit
                    ? FilledButton.icon(
                        onPressed: () async {
                          await Navigator.push<void>(
                            context,
                            AppPageRoute<void>(
                              builder: (_) =>
                                  LeaveEditPage(leaveId: widget.leaveId),
                            ),
                          );
                          await _load();
                        },
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit request'),
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _onReject,
                              child: const Text('Reject'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: FilledButton(
                              onPressed: _onApprove,
                              child: const Text('Approve'),
                            ),
                          ),
                        ],
                      ),
              ),
            )
          : null,
      body: _loading
          ? ListView(
              padding: AppThemeColors.listPagePadding,
              children: const [
                ShimmerCard(height: 76),
                SizedBox(height: AppSpacing.sm),
                ShimmerCard(height: 280),
              ],
            )
          : _loadError != null
              ? app_widgets.ErrorWidget(
                  message: _loadError!,
                  onRetry: _load,
                )
              : _buildBody(
                  context,
                  _entry!,
                  textPrimary,
                  textSecondary,
                  borderColor,
                ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    LeaveEntry entry,
    Color textPrimary,
    Color textSecondary,
    Color borderColor,
  ) {
    final typeLabel =
        (entry.leaveTypeName ?? entry.leaveTypeId)?.trim().isNotEmpty == true
            ? (entry.leaveTypeName ?? entry.leaveTypeId)!.trim()
            : '—';
    final st = entry.status.toLowerCase();
    final approved = st == 'approved' || st == 'accept';
    final rejected = st == 'rejected' || st == 'denied';

    return ListView(
      padding: AppThemeColors.listPagePadding,
      children: [
        CRMCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      typeLabel,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  StatusBadge(status: entry.status, type: 'leave'),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                [
                  _dateLine(entry),
                  if (_durationSubtitle(entry) != null) _durationSubtitle(entry)!,
                ].join(' · '),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textPrimary),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        CRMCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Details',
                style: AppTypography.sectionTitle(context)?.copyWith(
                      color: textSecondary,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _leaveCountField(entry, textPrimary, textSecondary),
              _divider(borderColor),
              _field(
                'Reason',
                entry.reason?.trim().isNotEmpty == true ? entry.reason!.trim() : '—',
                textPrimary,
                textSecondary,
              ),
              _divider(borderColor),
              if ((entry.attachmentUrl?.trim().isNotEmpty ?? false) ||
                  (entry.attachmentFileName?.trim().isNotEmpty ?? false))
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () => _openLeaveAttachment(entry),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            const Icon(Icons.attach_file, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                (entry.attachmentFileName?.trim().isNotEmpty ??
                                        false)
                                    ? entry.attachmentFileName!.trim()
                                    : 'View attachment',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: textPrimary,
                                  decoration: TextDecoration.underline,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(
                              Icons.open_in_new,
                              size: 16,
                              color: textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: () => _downloadLeaveAttachment(entry),
                        icon: const Icon(Icons.download_rounded, size: 16),
                        label: const Text('Download'),
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ),
                  ],
                )
              else
                _field('Attachment', '—', textPrimary, textSecondary),
              if (entry.rejectReason != null && entry.rejectReason!.trim().isNotEmpty) ...[
                _divider(borderColor),
                _field(
                  'Rejection Reason',
                  entry.rejectReason!.trim(),
                  textPrimary,
                  textSecondary,
                ),
              ],
              _divider(borderColor),
              _field('Applied On', _appliedOnLine(entry), textPrimary, textSecondary),
              if (approved &&
                  entry.approvedByName != null &&
                  entry.approvedByName!.trim().isNotEmpty) ...[
                _divider(borderColor),
                _field(
                  'Approved By',
                  entry.approvedByName!.trim(),
                  textPrimary,
                  textSecondary,
                ),
              ],
              if (rejected &&
                  entry.rejectedByName != null &&
                  entry.rejectedByName!.trim().isNotEmpty) ...[
                _divider(borderColor),
                _field(
                  'Rejected By',
                  entry.rejectedByName!.trim(),
                  textPrimary,
                  textSecondary,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _divider(Color borderColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Divider(height: 1, thickness: 1, color: borderColor),
    );
  }

  Widget _field(
    String label,
    String value,
    Color textPrimary,
    Color textSecondary, {
    String? extraValue,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        SelectableText(
          value,
          style: TextStyle(
            fontSize: 16,
            color: textPrimary,
            height: 1.35,
          ),
        ),
        if (extraValue != null && extraValue.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            extraValue,
            style: TextStyle(
              fontSize: 15,
              color: textPrimary,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }

  Widget _leaveCountField(
    LeaveEntry entry,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Leave count',
          style: TextStyle(
            fontSize: 13,
            color: textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Working days — weekends and company holidays excluded',
          style: TextStyle(
            fontSize: 12,
            color: textSecondary,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 6),
        SelectableText(
          _leaveDaysLine(entry),
          style: TextStyle(
            fontSize: 16,
            color: textPrimary,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}
