import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/utils/friendly_error_message.dart';
import '../../providers/lunch_provider.dart';
import '../../widgets/app_search_filter_bar.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/crm_text_field.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';
import '../../../data/models/lunch_model.dart';
import 'lunch_hub_chrome.dart';

class LunchEmployeesPage extends ConsumerStatefulWidget {
  const LunchEmployeesPage({super.key, this.embedded = false});

  /// Hub tab is already "Balances" — hide the inner heading.
  final bool embedded;

  @override
  ConsumerState<LunchEmployeesPage> createState() => _LunchEmployeesPageState();
}

class _LunchEmployeesPageState extends ConsumerState<LunchEmployeesPage> {
  late DateTime _from;
  late DateTime _to;
  String _search = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _from = DateTime(now.year, now.month, 1);
    _to = DateTime(now.year, now.month + 1, 0);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await ref.read(lunchProvider.notifier).loadEmployeeBalances(from: _from, to: _to);
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  bool _rangeMatchesLoaded(LunchState state) =>
      state.employeeBalancesFrom == _dateKey(_from) &&
      state.employeeBalancesTo == _dateKey(_to);

  String get _rangeLabel =>
      '${DateFormat('MMM d').format(_from)} – ${DateFormat('MMM d, yyyy').format(_to)}';

  DateTime get _defaultFrom {
    final now = DateTime.now();
    return DateTime(now.year, now.month, 1);
  }

  DateTime get _defaultTo {
    final now = DateTime.now();
    return DateTime(now.year, now.month + 1, 0);
  }

  bool get _isDefaultRange =>
      _dateOnly(_from) == _dateOnly(_defaultFrom) &&
      _dateOnly(_to) == _dateOnly(_defaultTo);

  void _resetToDefaultRange() {
    setState(() {
      _from = _defaultFrom;
      _to = _defaultTo;
    });
    _load();
  }

  int get _activeFilterCount => _isDefaultRange ? 0 : 1;

  List<String> get _filterLabels => [_rangeLabel];

  void _showFilterSheet() {
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final primaryColor = Theme.of(context).colorScheme.primary;
    var from = _from;
    var to = _to;

    showOpsBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Filters',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _resetToDefaultRange();
                    },
                    child: Text('Clear', style: TextStyle(color: primaryColor)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showBlurDateRangePicker(
                    context: ctx,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                    initialDateRange: DateTimeRange(start: from, end: to),
                  );
                  if (picked != null) {
                    setModal(() {
                      from = _dateOnly(picked.start);
                      to = _dateOnly(picked.end);
                    });
                  }
                },
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(
                  '${DateFormat('MMM d').format(from)} – ${DateFormat('MMM d, yyyy').format(to)}',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  setState(() {
                    _from = _dateOnly(from);
                    _to = _dateOnly(to);
                  });
                  Navigator.pop(ctx);
                  _load();
                },
                child: const Text('Apply'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAdjustDialog(LunchEmployeeBalance row) async {
    final amountCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();

    final ok = await showOpsBottomSheet<bool>(
      context: context,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 8,
          bottom: 20 + MediaQuery.viewInsetsOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Adjust balance — ${row.userName}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            CRMTextField(
              controller: amountCtrl,
              label: 'Amount (${AppConstants.currencySymbol})',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 8),
            CRMTextField(controller: reasonCtrl, label: 'Reason'),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Save'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    final amountText = amountCtrl.text.trim();
    final reason = reasonCtrl.text.trim();
    amountCtrl.dispose();
    reasonCtrl.dispose();

    if (ok != true || !mounted) return;
    final amount = num.tryParse(amountText);
    if (amount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount')),
      );
      return;
    }
    try {
      await ref.read(lunchProvider.notifier).adjustBalance(
        userId: row.userId,
        amount: amount,
        reason: reason,
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(lunchProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = LunchCardTone.title(dark);
    final textSecondary = LunchCardTone.subtitle(dark);

    final rows = state.employeeBalances.where((r) {
      if (_search.isEmpty) return true;
      return r.userName.toLowerCase().contains(_search.toLowerCase());
    }).toList();
    final rangeLoaded = _rangeMatchesLoaded(state);
    final loading = state.employeeBalancesLoading ||
        (!rangeLoaded && state.employeeBalancesError == null);
    final loadFailed = rangeLoaded &&
        !state.employeeBalancesLoading &&
        state.employeeBalancesError != null &&
        state.employeeBalances.isEmpty;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: AppThemeColors.pagePaddingAll,
        children: [
          if (!widget.embedded)
            const LunchPageTitle(
              title: 'Balances',
              subtitle: 'Net lunch change per employee for the selected date range.',
            ),
          AppSearchFilterBar(
            controller: _searchController,
            hintText: 'Search employees…',
            activeFilterCount: _activeFilterCount,
            onChanged: (v) => setState(() => _search = v.trim()),
            onClear: () {
              _searchController.clear();
              setState(() => _search = '');
            },
            onFilterTap: _showFilterSheet,
            padding: const EdgeInsets.only(top: 12, bottom: 8),
          ),
          LunchActiveFiltersRow(
            labels: _filterLabels,
            onRemove: _isDefaultRange ? null : (_) => _resetToDefaultRange(),
          ),
          if (loading)
            const TableSkeleton(rowCount: 6)
          else if (loadFailed)
            CRMCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    friendlyErrorMessage(state.employeeBalancesError),
                    style: TextStyle(color: textSecondary),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _load,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          else if (rows.isEmpty)
            CRMCard(
              child: Text(
                _search.isEmpty ? 'No employee data' : 'No employees match your search',
                style: TextStyle(color: textSecondary),
              ),
            )
          else
            ...rows.map(
              (row) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: CRMCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: LunchCardTone.well(dark),
                        child: Text(
                          row.userName.isNotEmpty ? row.userName[0].toUpperCase() : '?',
                          style: TextStyle(
                            fontSize: 14,
                            color: textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row.userName,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (row.runningBalance != null)
                              Text(
                                'Total balance: ${row.runningBalance} ${AppConstants.currencySymbol}',
                                style: TextStyle(fontSize: 11, color: textSecondary),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        '${row.periodNetChange >= 0 ? '+' : ''}${row.periodNetChange} ${AppConstants.currencySymbol}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: row.periodNetChange < 0
                              ? StatusInk.foreground(dark, StatusTone.bad)
                              : textPrimary,
                        ),
                      ),
                      TextButton(
                        onPressed: () => _showAdjustDialog(row),
                        child: const Text('Adjust'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
