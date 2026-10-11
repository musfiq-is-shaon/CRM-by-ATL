import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/sale_model.dart';
import '../../../data/models/status_config_model.dart';
import '../../providers/sale_provider.dart';
import '../../providers/status_config_provider.dart';
import '../../providers/company_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/currency_provider.dart';
import '../../../data/repositories/sale_repository.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/searchable_dropdown.dart';
import '../../widgets/create_company_dialog.dart';
import '../../widgets/celebration_shell.dart';
import '../../providers/order_provider.dart';
import 'order_form_page.dart';
import 'sale_company_tabs.dart';

class SaleDetailPage extends ConsumerStatefulWidget {
  final String saleId;

  const SaleDetailPage({super.key, required this.saleId});

  @override
  ConsumerState<SaleDetailPage> createState() => _SaleDetailPageState();
}

class _SaleDetailPageState extends ConsumerState<SaleDetailPage> {
  late ConfettiController _confettiController;
  bool _celebrating = false;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 3),
    );
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saleAsync = ref.watch(saleDetailProvider(widget.saleId));

    final surfaceColor = AppThemeColors.surfaceColor(context);
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final primaryColor = Theme.of(context).colorScheme.primary;
    final onHero = AppColors.onWash(Theme.of(context).brightness);

    return saleAsync.when(
      loading: () => OpsModuleScaffold(
      atmosphere: ModuleKind.sales,
        title: 'Deal Details',
        heroLeading: IconButton(
          tooltip: 'Back',
          icon: Icon(Icons.arrow_back, color: onHero),
          onPressed: () => Navigator.pop(context),
        ),
        body: const DetailSkeleton(),
      ),
      error: (error, stack) => OpsModuleScaffold(
      atmosphere: ModuleKind.sales,
        title: 'Deal Details',
        heroLeading: IconButton(
          tooltip: 'Back',
          icon: Icon(Icons.arrow_back, color: onHero),
          onPressed: () => Navigator.pop(context),
        ),
        body: Center(
          child: Text('Error: $error', style: TextStyle(color: textPrimary)),
        ),
      ),
      data: (sale) => CelebrationShell(
        celebrating: _celebrating,
        confettiController: _confettiController,
        title: 'You won!',
        message: 'This deal is marked Closed Won.',
        icon: Icons.emoji_events_rounded,
        child: _buildContent(
          context,
          sale,
          surfaceColor,
          textPrimary,
          textSecondary,
          primaryColor,
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    Sale sale,
    Color surfaceColor,
    Color textPrimary,
    Color textSecondary,
    Color primaryColor,
  ) {
    final onHero = AppColors.onWash(Theme.of(context).brightness);
    final companyId = sale.companyId ?? sale.company?.id;
    return OpsModuleScaffold(
      atmosphere: ModuleKind.sales,
      title: sale.prospect,
      subtitle: sale.company?.name ?? 'No company',
      heroLeading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back, color: onHero),
        onPressed: () => Navigator.pop(context),
      ),
      heroTrailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!sale.isClosedWon)
            IconButton(
              tooltip: 'Edit deal',
              icon: Icon(Icons.edit_outlined, color: onHero),
              onPressed: () {
                Navigator.push(
                  context,
                  AppPageRoute(
                    builder: (context) => SaleFormPage(sale: sale),
                  ),
                );
              },
            ),
          IconButton(
            tooltip: 'Delete deal',
            icon: Icon(Icons.delete_outline, color: onHero),
            onPressed: () => _showDeleteDialog(context, sale),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: _buildFacts(
              context,
              sale,
              textPrimary,
              textSecondary,
              primaryColor,
            ),
          ),
          Expanded(
            child: SaleCompanyTabs(
              saleId: sale.id,
              companyId: companyId,
              companyName: sale.company?.name ?? '',
              onOpenDeal: (id) {
                Navigator.push(
                  context,
                  AppPageRoute(
                    builder: (_) => SaleDetailPage(saleId: id),
                  ),
                );
              },
              activity: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLogsSection(
                    context,
                    sale.id,
                    surfaceColor,
                    textPrimary,
                    textSecondary,
                    primaryColor,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _buildActivitySection(
                    context,
                    sale.id,
                    surfaceColor,
                    textPrimary,
                    textSecondary,
                    primaryColor,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFacts(
    BuildContext context,
    Sale sale,
    Color textPrimary,
    Color textSecondary,
    Color primaryColor,
  ) {
    final close = sale.expectedClosingDate;
    final remaining = close == null ? '—' : _remainingLabel(close);
    final overdue = close != null && _isOverdue(close);
    final kam = sale.company?.kamUser?.name;
    final next = sale.nextAction?.trim();
    final nextDate = sale.nextActionDate;
    return CRMCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (sale.category != null && sale.category!.trim().isNotEmpty) ...[
                StatusBadge(
                  status: sale.category!.toUpperCase(),
                  type: 'category',
                  compact: true,
                ),
                const SizedBox(width: 6),
              ],
              StatusBadge(status: sale.status, type: 'sale', compact: true),
              const Spacer(),
              if (!sale.isClosedWon)
              PopupMenuButton<String>(
                position: PopupMenuPosition.under,
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.darkCard
                    : const Color(0xFFFFFBF5),
                elevation: 6,
                shadowColor: Colors.black26,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                onSelected: (status) => _applyStatus(context, sale, status),
                itemBuilder: (context) {
                  return _pipelineStatuses().map((status) {
                    final selected = status == sale.status;
                    return PopupMenuItem<String>(
                      value: status,
                      enabled: !selected,
                      height: 40,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _getStatusDisplayText(status),
                            style: uiTextStyle(
                              fontSize: 14,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: textPrimary,
                            ),
                          ),
                          if (selected) ...[
                            const SizedBox(width: 12),
                            Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: primaryColor,
                            ),
                          ],
                        ],
                      ),
                    );
                  }).toList();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Text(
                    'Update',
                    style: uiTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _metric(
                  'Revenue',
                  _money(sale.expectedRevenue),
                  textSecondary,
                  textPrimary,
                ),
              ),
              Expanded(
                child: _metric(
                  'Closing',
                  close == null ? '—' : _shortDay(close),
                  textSecondary,
                  textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _metric(
                  'Remaining',
                  remaining,
                  textSecondary,
                  overdue ? Theme.of(context).colorScheme.error : textPrimary,
                ),
              ),
              Expanded(
                child: _metric(
                  'KAM',
                  (kam == null || kam.isEmpty) ? '—' : kam,
                  textSecondary,
                  textPrimary,
                ),
              ),
            ],
          ),
          if (next != null && next.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              nextDate == null ? 'Next · $next' : 'Next · $next · ${_shortDay(nextDate)}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: uiTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metric(String label, String value, Color labelColor, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: uiTextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: uiTextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Widget _buildLogsSection(
    BuildContext context,
    String saleId,
    Color surfaceColor,
    Color textPrimary,
    Color textSecondary,
    Color primaryColor,
  ) {
    final logsAsync = ref.watch(saleLogsProvider(saleId));

    return logsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (e, st) => const SizedBox.shrink(),
      data: (logs) {
        if (logs.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Status history',
              style: AppTypography.sectionTitle(context)?.copyWith(
                    color: textPrimary,
                  ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ...logs.map(
              (log) => Padding(
                padding: AppThemeColors.cardListItemMargin,
                child: CRMCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (log.status != null)
                            StatusBadge(status: log.status!, type: 'sale'),
                          const Spacer(),
                          if (log.createdAt != null)
                            Text(
                              _formatDate(log.createdAt!),
                              style: TextStyle(
                                fontSize: 12,
                                color: textSecondary,
                              ),
                            ),
                        ],
                      ),
                      if (log.note != null && log.note!.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          log.note!,
                          style: TextStyle(color: textSecondary, fontSize: 14),
                        ),
                      ],
                      if (log.changedByUser != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'By ${log.changedByUser!.name}',
                          style: TextStyle(fontSize: 12, color: primaryColor),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildActivitySection(
    BuildContext context,
    String saleId,
    Color surfaceColor,
    Color textPrimary,
    Color textSecondary,
    Color primaryColor,
  ) {
    final activitiesAsync = ref.watch(saleActivitiesProvider(saleId));

    return activitiesAsync.when(
      loading: () => const ListSkeletonLoader(itemCount: 3, shrinkWrap: true),
      error: (error, stack) => Text(
        'Error loading activities',
        style: TextStyle(color: textSecondary),
      ),
      data: (activities) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Activities',
                  style: AppTypography.sectionTitle(context)?.copyWith(
                        color: textPrimary,
                      ),
                ),
                TextButton.icon(
                  onPressed: () => _showAddActivityDialog(context, saleId),
                  icon: Icon(Icons.add, size: 18, color: primaryColor),
                  label: Text(
                    'Add Activity',
                    style: TextStyle(color: primaryColor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (activities.isEmpty)
              Container(
                padding: AppThemeColors.pagePaddingAll,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    'No activities yet',
                    style: TextStyle(color: textSecondary),
                  ),
                ),
              )
            else
              ...activities.map(
                (activity) => _buildActivityItem(
                  activity,
                  surfaceColor,
                  textPrimary,
                  textSecondary,
                  primaryColor,
                ),
              ),
          ],
        );
      },
    );
  }

  void _showAddActivityDialog(BuildContext context, String saleId) {
    final titleController = TextEditingController();
    final noteController = TextEditingController();
    DateTime selectedDate = DateTime.now();

    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final surfaceColor = AppThemeColors.surfaceColor(context);
    final primaryColor = Theme.of(context).colorScheme.primary;

    showBlurDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: surfaceColor,
          title: Text('Add Activity', style: TextStyle(color: textPrimary)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  scrollPadding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
                  ),
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  controller: titleController,
                  style: TextStyle(color: textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Title *',
                    labelStyle: TextStyle(color: textSecondary),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  scrollPadding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
                  ),
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  controller: noteController,
                  style: TextStyle(color: textPrimary),
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Note',
                    labelStyle: TextStyle(color: textSecondary),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                InkWell(
                  onTap: () async {
                    final date = await showBlurDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (date != null) {
                      setDialogState(() => selectedDate = date);
                    }
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Date',
                      labelStyle: TextStyle(color: textSecondary),
                      border: const OutlineInputBorder(),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                          style: TextStyle(color: textPrimary),
                        ),
                        Icon(Icons.calendar_today, color: textSecondary),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: TextStyle(color: textSecondary)),
            ),
            TextButton(
              onPressed: () async {
                if (titleController.text.isNotEmpty) {
                  try {
                    await ref
                        .read(saleRepositoryProvider)
                        .createSaleActivity(
                          saleId: saleId,
                          title: titleController.text,
                          date: selectedDate,
                          note: noteController.text.isNotEmpty
                              ? noteController.text
                              : null,
                        );
                    // Refresh activities
                    ref.invalidate(saleActivitiesProvider(saleId));
                    if (context.mounted) Navigator.pop(context);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text('Error: $e')));
                    }
                  }
                }
              },
              child: Text('Add', style: TextStyle(color: primaryColor)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityItem(
    dynamic activity,
    Color surfaceColor,
    Color textPrimary,
    Color textSecondary,
    Color primaryColor,
  ) {
    return Container(
      margin: AppThemeColors.cardListItemMargin,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: primaryColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  activity.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (activity.note != null && activity.note!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              activity.note!,
              style: TextStyle(color: textSecondary, fontSize: 14),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (activity.date != null)
                Text(
                  _formatDate(activity.date!),
                  style: TextStyle(color: textSecondary, fontSize: 12),
                ),
              if (activity.createdByUser != null)
                Text(
                  'by ${activity.createdByUser.name}',
                  style: TextStyle(color: textSecondary, fontSize: 12),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String _shortDay(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final year = (date.year % 100).toString().padLeft(2, '0');
    return '${date.day} ${months[date.month - 1]} $year';
  }

  bool _isOverdue(DateTime close) {
    final today = DateUtils.dateOnly(DateTime.now());
    return DateUtils.dateOnly(close).isBefore(today);
  }

  String _remainingLabel(DateTime close) {
    final today = DateUtils.dateOnly(DateTime.now());
    final days = DateUtils.dateOnly(close).difference(today).inDays;
    if (days == 0) return 'Due today';
    if (days > 0) return '${days}d left';
    return '${-days}d overdue';
  }

  String _money(double? value) {
    final digits = (value ?? 0).round().abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    final sign = (value ?? 0) < 0 ? '-' : '';
    return '$sign${AppConstants.currencySymbol}$buf';
  }

  List<String> _pipelineStatuses() {
    final cfg = ref.read(statusConfigProvider).valueOrNull;
    var pipeline = List<String>.from(
      cfg != null && cfg.salesStatuses.isNotEmpty
          ? cfg.salesStatuses
          : StatusConfig.defaultDealPipelineStatuses,
    );
    if (pipeline.length > 24) {
      pipeline = pipeline.take(24).toList();
    }
    return pipeline;
  }

  Future<void> _applyStatus(
    BuildContext context,
    Sale sale,
    String status,
  ) async {
    if (sale.status == status || sale.isClosedWon) return;
    await ref.read(salesProvider.notifier).changeSaleStatus(
          id: sale.id,
          status: status,
          changedByUserId: ref.read(currentUserIdProvider),
        );
    ref.invalidate(saleDetailProvider(sale.id));
    ref.invalidate(saleLogsProvider(sale.id));
    if (status != 'closed_won' || !context.mounted) return;
    HapticFeedback.mediumImpact();
    Sale freshSale;
    try {
      freshSale = await ref.read(saleRepositoryProvider).getSaleById(sale.id);
    } catch (_) {
      freshSale = sale.copyWith(status: 'closed_won');
    }
    if (freshSale.status != 'closed_won') {
      freshSale = freshSale.copyWith(status: 'closed_won');
    }
    setState(() => _celebrating = true);
    _confettiController.play();
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    _confettiController.stop();
    setState(() => _celebrating = false);
    if (!context.mounted) return;
    await showOpsFormSheet<bool>(
      context: context,
      builder: (_) => OrderFormPage(closedWonSale: freshSale),
    );
    if (mounted) {
      await ref.read(ordersProvider.notifier).loadOrders();
      ref.invalidate(salesProvider);
      ref.invalidate(saleDetailProvider(sale.id));
    }
  }

  String _getStatusDisplayText(String status) {
    switch (status) {
      case 'closed_won':
        return 'Closed Won';
      case 'closed_lost':
        return 'Closed Lost';
      default:
        return status.substring(0, 1).toUpperCase() + status.substring(1);
    }
  }

  void _showDeleteDialog(BuildContext context, Sale? sale) {
    if (sale == null) return;

    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final surfaceColor = AppThemeColors.surfaceColor(context);

    showBlurDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: surfaceColor,
        title: Text('Delete Deal', style: TextStyle(color: textPrimary)),
        content: Text(
          'Are you sure you want to delete "${sale.prospect}"? This action cannot be undone.',
          style: TextStyle(color: textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel', style: TextStyle(color: textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              try {
                await ref.read(salesProvider.notifier).deleteSale(sale.id);
                ref.invalidate(saleDetailProvider(sale.id));
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Could not delete deal: ${e.toString().replaceFirst('Exception: ', '')}',
                      ),
                      backgroundColor: Theme.of(context).colorScheme.error,
                    ),
                  );
                }
              }
            },
            child: Text(
              'Delete',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}

class SaleFormPage extends ConsumerStatefulWidget {
  final Sale? sale;

  const SaleFormPage({super.key, this.sale});

  @override
  ConsumerState<SaleFormPage> createState() => _SaleFormPageState();
}

class _SaleFormPageState extends ConsumerState<SaleFormPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _prospectController;
  late TextEditingController _revenueController;
  late TextEditingController _closingDateController;
  late TextEditingController _nextActionController;
  late TextEditingController _nextActionDateController;
  late ConfettiController _confettiController;
  String _category = 'warm';
  String _status = 'lead';
  String? _selectedCompanyId;
  bool _isLoading = false;
  bool _celebrating = false;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 3),
    );
    _prospectController = TextEditingController(
      text: widget.sale?.prospect ?? '',
    );
    _revenueController = TextEditingController(
      text: widget.sale?.expectedRevenue?.toString() ??
          (widget.sale == null ? '0.00' : ''),
    );
    _closingDateController = TextEditingController(
      text: widget.sale?.expectedClosingDate != null
          ? '${widget.sale!.expectedClosingDate!.year}-${widget.sale!.expectedClosingDate!.month.toString().padLeft(2, '0')}-${widget.sale!.expectedClosingDate!.day.toString().padLeft(2, '0')}'
          : '',
    );
    _nextActionController = TextEditingController(
      text: widget.sale?.nextAction ?? '',
    );
    _nextActionDateController = TextEditingController(
      text: widget.sale?.nextActionDate != null
          ? '${widget.sale!.nextActionDate!.year}-${widget.sale!.nextActionDate!.month.toString().padLeft(2, '0')}-${widget.sale!.nextActionDate!.day.toString().padLeft(2, '0')}'
          : '',
    );
    if (widget.sale != null) {
      _category = widget.sale!.category ?? 'warm';
      _status = widget.sale!.status;
      _selectedCompanyId = widget.sale!.companyId;
    }

    // Load companies and users for the form
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(companiesProvider.notifier).loadCompanies();
      ref.read(usersProvider.notifier).loadUsers();
      ref.read(currenciesProvider.notifier).loadCurrencies();
    });
  }

  @override
  void dispose() {
    _confettiController.dispose();
    _prospectController.dispose();
    _revenueController.dispose();
    _closingDateController.dispose();
    _nextActionController.dispose();
    _nextActionDateController.dispose();
    super.dispose();
  }

  Future<void> _showCreateCompanyDialog(BuildContext context) async {
    final result = await showCreateCompanyDialog(context, ref);
    if (result != null && mounted) {
      setState(() => _selectedCompanyId = result);
    }
  }

  Future<void> _pickDealCompany() async {
    final companies = ref.read(companiesProvider).companies;
    if (!mounted) return;
    await showSearchPicker<String>(
      context: context,
      title: 'Company',
      items: companies.map((c) => c.id).toList(),
      selected: _selectedCompanyId,
      itemLabel: (id) =>
          companies.where((c) => c.id == id).firstOrNull?.name ?? '',
      searchHint: 'Search companies',
      addLabel: 'Add company',
      onAdd: () => _showCreateCompanyDialog(context),
      onSelected: (value) {
        if (!mounted || value == null) return;
        setState(() => _selectedCompanyId = value);
      },
    );
  }

  Future<void> _pickYmdField(TextEditingController controller) async {
    final current = DateTime.tryParse(controller.text);
    final date = await showBlurDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (date == null) return;
    setState(() {
      controller.text =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    });
  }

  String _saleFormEnumLabel(String raw) {
    if (raw.isEmpty) return '—';
    switch (raw) {
      case 'closed_won':
        return 'Closed Won';
      case 'closed_lost':
        return 'Closed Lost';
      case 'in_progress':
        return 'In Progress';
      default:
        final t = raw.replaceAll('_', ' ');
        if (t.isEmpty) return '—';
        return t[0].toUpperCase() + t.substring(1);
    }
  }

  Future<void> _saveSale() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      if (widget.sale == null) {
        // Create new sale - need companyId
        if (_selectedCompanyId == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please select a company')),
          );
          setState(() => _isLoading = false);
          return;
        }

        final closing = DateTime.tryParse(_closingDateController.text);
        if (closing == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pick an expected close date')),
          );
          setState(() => _isLoading = false);
          return;
        }
        final revenue = double.tryParse(_revenueController.text.trim());
        if (revenue == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Enter the expected revenue')),
          );
          setState(() => _isLoading = false);
          return;
        }

        await ref.read(salesProvider.notifier).createSale(
              companyId: _selectedCompanyId!,
              prospect: _prospectController.text.trim(),
              expectedClosingDate: closing,
              category: _category,
              expectedRevenue: revenue,
              status: _status,
            );

        if (!mounted) return;
        HapticFeedback.mediumImpact();
        setState(() {
          _isLoading = false;
          _celebrating = true;
        });
        _confettiController.play();
        await Future.delayed(const Duration(milliseconds: 2800));
        if (mounted) {
          Navigator.pop(context);
        }
        return;
      }

      if (widget.sale!.isClosedWon) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Closed Won deals cannot be updated.')),
        );
        setState(() => _isLoading = false);
        return;
      }

      // Update existing sale
      final nextActionDate = _nextActionDateController.text.isNotEmpty
          ? DateTime.tryParse(_nextActionDateController.text)
          : null;

      await ref
          .read(salesProvider.notifier)
          .updateSale(
            id: widget.sale!.id,
            prospect: _prospectController.text,
            category: _category,
            expectedRevenue: double.tryParse(_revenueController.text),
            expectedClosingDate: DateTime.tryParse(_closingDateController.text),
            companyId: _selectedCompanyId,
            nextAction: _nextActionController.text.trim().isEmpty
                ? null
                : _nextActionController.text.trim(),
            nextActionDate: nextActionDate,
          );

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted && !_celebrating) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final onHero = AppColors.onWash(Theme.of(context).brightness);

    return CelebrationShell(
      celebrating: _celebrating,
      confettiController: _confettiController,
      title: 'Congratulations!',
      message: 'Your new deal is in the pipeline.',
      child: OpsFormScaffold(
      atmosphere: ModuleKind.sales,
        title: widget.sale == null ? 'New Deal' : 'Edit Deal',
        subtitle: 'Pipeline opportunity',
        submitLabel: 'Save',
        submitLoading: _isLoading,
        submitEnabled: !_celebrating,
        onSubmit: _saveSale,
        heroLeading: IconButton(
          tooltip: 'Back',
          icon: Icon(Icons.arrow_back_rounded, color: onHero),
          onPressed: _celebrating ? null : () => Navigator.pop(context),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            shrinkWrap: OpsFormSheetScope.isSheet(context),
            primary: OpsFormSheetScope.isSheet(context) ? false : null,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              OpsComposer(
                children: [
                  OpsComposerTitle(
                    controller: _prospectController,
                    hint: 'Deal name or prospect',
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter a deal name';
                      }
                      return null;
                    },
                  ),
                  Builder(
                    builder: (context) {
                      final companiesState = ref.watch(companiesProvider);
                      final companyName = companiesState.companies
                          .where((c) => c.id == _selectedCompanyId)
                          .firstOrNull
                          ?.name;
                      final cfg = ref.watch(statusConfigProvider).valueOrNull;
                      final categories = List<String>.from(
                        cfg != null && cfg.salesCategories.isNotEmpty
                            ? cfg.salesCategories
                            : const ['hot', 'warm', 'cold'],
                      );
                      final pipeline = List<String>.from(
                        cfg != null && cfg.salesStatuses.isNotEmpty
                            ? cfg.salesStatuses
                            : StatusConfig.defaultDealPipelineStatuses,
                      );
                      if (categories.isEmpty) {
                        categories.addAll(
                          List<String>.from(['hot', 'warm', 'cold']),
                        );
                      }
                      if (pipeline.isEmpty) {
                        pipeline.addAll(
                          List<String>.from(
                            StatusConfig.defaultDealPipelineStatuses,
                          ),
                        );
                      }

                      if (!categories.contains(_category)) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!mounted) return;
                          setState(() => _category = categories.first);
                        });
                      }
                      if (widget.sale == null && !pipeline.contains(_status)) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!mounted) return;
                          setState(() => _status = pipeline.first);
                        });
                      }

                      final categoryValue = categories.contains(_category)
                          ? _category
                          : categories.first;

                      final creating = widget.sale == null;
                      final statusValue = pipeline.contains(_status)
                          ? _status
                          : pipeline.first;
                      final close = _closingDateController.text.trim();
                      final nextDate = _nextActionDateController.text.trim();
                      return OpsCapsuleWrap(
                        children: [
                          OpsCapsule(
                            icon: Icons.apartment_rounded,
                            label: 'Company',
                            value: companyName ?? 'Choose',
                            filled: companyName != null,
                            onTap: _pickDealCompany,
                          ),
                          OpsMenuCapsule<String>(
                            icon: Icons.local_fire_department_outlined,
                            label: 'Priority',
                            value: categoryValue,
                            onChanged: (value) =>
                                setState(() => _category = value),
                            options: categories
                                .map(
                                  (c) => OpsMenuOption(
                                    value: c,
                                    label: _saleFormEnumLabel(c),
                                  ),
                                )
                                .toList(),
                          ),
                          if (creating)
                            OpsMenuCapsule<String>(
                              icon: Icons.flag_outlined,
                              label: 'Status',
                              value: statusValue,
                              onChanged: (value) =>
                                  setState(() => _status = value),
                              options: pipeline
                                  .map(
                                    (s) => OpsMenuOption(
                                      value: s,
                                      label: _saleFormEnumLabel(s),
                                    ),
                                  )
                                  .toList(),
                            ),
                          OpsInlineCapsule(
                            icon: Icons.payments_outlined,
                            label: 'Revenue',
                            controller: _revenueController,
                            hint: '0.00',
                            prefixText: '${AppConstants.currencySymbol} ',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                          OpsCapsule(
                            icon: Icons.event_rounded,
                            label: 'Close',
                            value: close.isEmpty ? 'Choose' : close,
                            filled: close.isNotEmpty,
                            onTap: () => _pickYmdField(_closingDateController),
                          ),
                          if (!creating) ...[
                            OpsInlineCapsule(
                              icon: Icons.notes_rounded,
                              label: 'Next',
                              controller: _nextActionController,
                              hint: 'Follow up',
                            ),
                            OpsCapsule(
                              icon: Icons.event_available_outlined,
                              label: 'When',
                              value: nextDate.isEmpty ? 'Choose' : nextDate,
                              filled: nextDate.isNotEmpty,
                              onTap: () =>
                                  _pickYmdField(_nextActionDateController),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),

            ],
          ),
        ),
      ),
    );
  }
}
