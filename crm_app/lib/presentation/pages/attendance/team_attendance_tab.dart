import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/utils/async_load_helper.dart';
import '../../../core/utils/attendance_week_utils.dart';
import '../../../data/models/attendance_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../providers/user_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/list_page_state.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/searchable_dropdown.dart';
import 'widgets/records_list.dart';

/// Admin-only tab: `GET /api/attendance/all` — everyone’s attendance, optional user filter.
class TeamAttendanceTab extends ConsumerStatefulWidget {
  const TeamAttendanceTab({super.key});

  @override
  ConsumerState<TeamAttendanceTab> createState() => _TeamAttendanceTabState();
}

class _TeamAttendanceTabState extends ConsumerState<TeamAttendanceTab> {
  static const _periods = [
    'today',
    'yesterday',
    'week',
    'last_week',
    'month',
    'last_month',
    'year',
    'last_year',
  ];

  String _period = 'today';
  String? _filterUserId;
  List<AttendanceRecord> _rows = [];
  bool _loading = false;
  String? _error;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool refresh = false}) async {
    final gen = ++_loadGeneration;
    final hadCache = _rows.isNotEmpty;
    setState(() {
      _error = null;
      if (!hadCache) {
        _loading = true;
        _rows = [];
      } else if (refresh || hadCache) {
        _loading = true;
      }
    });
    try {
      final usersState = ref.read(usersProvider);
      if (usersState.users.isEmpty) {
        await ref.read(usersProvider.notifier).loadUsers();
      }
      if (!mounted || gen != _loadGeneration) return;

      final repo = ref.read(attendanceRepositoryProvider);
      final rows = sortAttendanceRecordsByDateDesc(
        await repo.getAllAttendance(
          period: _period,
          userId: _filterUserId,
        ),
      );
      if (!mounted || gen != _loadGeneration) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || gen != _loadGeneration) return;
      final msg = asyncLoadError(e);
      setState(() {
        _error = msg;
        _loading = false;
      });
      if (hadCache && mounted) {
        showRefreshErrorSnackBar(context, msg);
      }
    }
  }

  String _fmtPeriod(String p) {
    return switch (p) {
      'today' => 'Today',
      'yesterday' => 'Yesterday',
      'week' => 'This week',
      'last_week' => 'Last week',
      'month' => 'This month',
      'last_month' => 'Last month',
      'year' => 'This year',
      'last_year' => 'Last year',
      _ => p.replaceAll('_', ' '),
    };
  }

  /// Prefer API-embedded [AttendanceRecord.user], else match [users] by id (same as backend ids).
  String _userLabel(AttendanceRecord r, List<User> users) {
    final n = r.user?.name.trim();
    if (n != null && n.isNotEmpty) return n;
    final e = r.user?.email.trim();
    if (e != null && e.isNotEmpty) return e;

    if (r.userId.isNotEmpty) {
      for (final u in users) {
        if (attendanceUserIdsEqual(u.id, r.userId)) {
          final name = u.name.trim();
          if (name.isNotEmpty) return name;
          final em = u.email.trim();
          if (em.isNotEmpty) return em;
          break;
        }
      }
    }
    if (r.userId.isNotEmpty) return r.userId;
    return 'User';
  }

  List<_TeamEntry> _entries(List<User> users) {
    final byPerson = <String, List<AttendanceRecord>>{};
    final order = <String>[];
    for (final row in _rows) {
      final key = row.userId.isNotEmpty ? row.userId : 'row-${row.id}';
      byPerson.putIfAbsent(key, () {
        order.add(key);
        return <AttendanceRecord>[];
      }).add(row);
    }
    final canGroup = byPerson.values.any((group) => group.length > 1);
    if (!canGroup) {
      return [
        for (final row in _rows)
          _TeamEntry.record(row, name: _userLabel(row, users)),
      ];
    }

    final keys = [...order]..sort((a, b) {
        final left = _userLabel(byPerson[a]!.first, users).toLowerCase();
        final right = _userLabel(byPerson[b]!.first, users).toLowerCase();
        return left.compareTo(right);
      });
    final entries = <_TeamEntry>[];
    for (final key in keys) {
      final group = byPerson[key]!;
      entries.add(_TeamEntry.header(_userLabel(group.first, users)));
      for (final row in group) {
        entries.add(_TeamEntry.record(row));
      }
    }
    return entries;
  }

  Future<void> _pickPerson(List<User> people) async {
    await showSearchPicker<User>(
      context: context,
      title: 'Person',
      items: people,
      selected: people.where((u) => u.id == _filterUserId).firstOrNull,
      searchHint: 'Search people',
      allowClear: true,
      isSelected: (user) => user.id == _filterUserId,
      itemLabel: _personName,
      onSelected: (user) {
        if (!mounted) return;
        setState(() => _filterUserId = user?.id);
        _load();
      },
    );
  }

  String _personName(User user) {
    final name = user.name.trim();
    if (name.isNotEmpty) return name;
    final email = user.email.trim();
    if (email.isNotEmpty) return email;
    return 'User';
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AttendanceCardTone.title(context.themeDark);
    final usersState = ref.watch(usersProvider);
    final people = [...usersState.users]..sort(
        (a, b) => _personName(a).toLowerCase().compareTo(
              _personName(b).toLowerCase(),
            ),
      );
    User? selectedPerson;
    for (final user in people) {
      if (user.id == _filterUserId) {
        selectedPerson = user;
        break;
      }
    }
    final entries = _entries(usersState.users);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: AppThemeColors.pagePaddingAll,
          child: OpsCapsuleWrap(
            children: [
              OpsCapsule(
                icon: Icons.person_outline_rounded,
                label: 'Person',
                value: selectedPerson == null
                    ? 'Everyone'
                    : _personName(selectedPerson),
                filled: selectedPerson != null,
                onTap: () => _pickPerson(people),
              ),
              OpsMenuCapsule<String>(
                icon: Icons.date_range_rounded,
                label: 'Period',
                value: _period,
                onChanged: (v) {
                  setState(() => _period = v);
                  _load();
                },
                options: _periods
                    .map((p) => OpsMenuOption(value: p, label: _fmtPeriod(p)))
                    .toList(),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListPageState(
            isLoading: _loading && _rows.isEmpty,
            isRefreshing: _loading && _rows.isNotEmpty,
            hasCachedData: _rows.isNotEmpty,
            error: _error,
            isEmpty: _rows.isEmpty,
            onRetry: () => _load(),
            emptyTitle: 'No attendance rows',
            emptySubtitle:
                'for ${_fmtPeriod(_period)}${_filterUserId != null ? ' (filtered)' : ''}',
            emptyIcon: Icons.groups_outlined,
            content: RefreshIndicator(
              onRefresh: () => _load(refresh: true),
              child: FadeInContent(
                child: ListView.builder(
                  padding: AppThemeColors.pagePaddingHorizontal
                      .add(const EdgeInsets.only(bottom: 24)),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    if (entry.header != null) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 8),
                        child: Text(
                          entry.header!,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: textPrimary,
                          ),
                        ),
                      );
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: RecordTile(
                        record: entry.record!,
                        userHeader: entry.name,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TeamEntry {
  const _TeamEntry.header(this.header)
      : record = null,
        name = null;

  const _TeamEntry.record(this.record, {this.name}) : header = null;

  final String? header;
  final AttendanceRecord? record;
  final String? name;
}
