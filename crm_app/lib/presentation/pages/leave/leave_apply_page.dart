import 'dart:async';
import 'dart:convert';

import 'package:confetti/confetti.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../data/models/leave_model.dart';
import '../../../data/repositories/leave_repository.dart';
import '../../providers/leave_provider.dart';
import '../../widgets/celebration_shell.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/status_badge.dart';

class LeaveApplyPage extends ConsumerStatefulWidget {
  const LeaveApplyPage({super.key});

  @override
  ConsumerState<LeaveApplyPage> createState() => _LeaveApplyPageState();
}

class _LeaveApplyPageState extends ConsumerState<LeaveApplyPage> {
  static const _kAllowedAttachmentExts = <String>[
    'pdf',
    'jpg',
    'jpeg',
    'png',
    'svg',
  ];

  String? _leaveTypeId;
  LeaveApplyDurationMode _durationMode = LeaveApplyDurationMode.singleDay;

  DateTime? _leaveDate;
  DateTime? _rangeStart;
  DateTime? _rangeEnd;

  LeaveHalfDayPart? _halfDayPart;
  final _reasonCtrl = TextEditingController();
  bool _submitting = false;
  bool _celebrating = false;
  late ConfettiController _confettiController;
  Timer? _workingDaysDebounce;
  int? _workingDays;
  bool _workingDaysLoading = false;
  String? _attachmentFileName;
  String? _attachmentData;
  bool _existingLeavesLoading = false;
  String? _existingLeavesError;
  List<LeaveEntry> _existingLeaves = const [];
  String? _nonWorkingDayMessage;

  @override
  void dispose() {
    _workingDaysDebounce?.cancel();
    _confettiController.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 3),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.wait([
        ref.read(leaveProvider.notifier).loadTypes(),
        ref.read(leaveProvider.notifier).loadMyBalances(),
      ]);
      await _loadExistingMyLeaves();
    });
  }

  Future<void> _loadExistingMyLeaves() async {
    if (!mounted) return;
    setState(() {
      _existingLeavesLoading = true;
      _existingLeavesError = null;
    });
    try {
      final repo = ref.read(leaveRepositoryProvider);
      final rows = await repo.getMyLeaves();
      if (!mounted) return;
      setState(() {
        _existingLeaves = rows;
        _existingLeavesLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _existingLeavesLoading = false;
        _existingLeavesError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  static String _fmtBalance(double v) {
    if (v == v.roundToDouble()) return v.round().toString();
    return v.toStringAsFixed(1);
  }

  /// Remaining days for this leave type, or `null` if no balance row.
  static double? _balanceForType(String typeId, List<LeaveBalanceRow> rows) {
    for (final r in rows) {
      if (r.leaveTypeId == typeId) return r.remainingDays;
    }
    return null;
  }

  bool _datesComplete() {
    switch (_durationMode) {
      case LeaveApplyDurationMode.singleDay:
      case LeaveApplyDurationMode.halfDay:
        return _leaveDate != null;
      case LeaveApplyDurationMode.multipleDays:
        return _rangeStart != null &&
            _rangeEnd != null &&
            !_rangeEnd!.isBefore(_rangeStart!);
    }
  }

  /// Working days consumed by this request (0.5 per day for half-day mode).
  double _requestedLeaveDays() {
    if (_workingDays == null) return 0;
    switch (_durationMode) {
      case LeaveApplyDurationMode.halfDay:
        return _workingDays! * 0.5;
      case LeaveApplyDurationMode.singleDay:
      case LeaveApplyDurationMode.multipleDays:
        return _workingDays!.toDouble();
    }
  }

  bool get _selectedPeriodHasNoWorkingDay =>
      !_workingDaysLoading && _datesComplete() && (_workingDays ?? 0) == 0;

  bool _canSubmit(LeaveState leaveState) {
    if (_submitting || _celebrating) return false;
    if (_existingLeavesLoading) return false;
    if (_existingLeavesError != null) return false;
    if (leaveState.balancesLoading) return false;
    if (leaveState.balancesError != null) return false;
    if (_hasDateOverlapWithExistingLeave() != null) return false;
    if (_leaveTypeId == null || _leaveTypeId!.isEmpty) return false;
    if (!_datesComplete()) return false;
    if (_workingDays == null) return false;
    if (_selectedPeriodHasNoWorkingDay) return false;

    return _requestedLeaveDays() > 0;
  }

  DateTimeRange? _selectedRange() {
    switch (_durationMode) {
      case LeaveApplyDurationMode.singleDay:
      case LeaveApplyDurationMode.halfDay:
        if (_leaveDate == null) return null;
        final d = _dateOnly(_leaveDate!);
        return DateTimeRange(start: d, end: d);
      case LeaveApplyDurationMode.multipleDays:
        if (_rangeStart == null || _rangeEnd == null) return null;
        final s = _dateOnly(_rangeStart!);
        final e = _dateOnly(_rangeEnd!);
        if (e.isBefore(s)) return null;
        return DateTimeRange(start: s, end: e);
    }
  }

  bool _isBlockingLeaveStatus(String status) {
    final s = status.trim().toLowerCase();
    return s != 'rejected' && s != 'cancelled' && s != 'canceled' && s != 'withdrawn';
  }

  LeaveEntry? _hasDateOverlapWithExistingLeave() {
    final selected = _selectedRange();
    if (selected == null) return null;
    for (final e in _existingLeaves) {
      if (!_isBlockingLeaveStatus(e.status)) continue;
      final s = e.startDate;
      final en = e.endDate ?? e.startDate;
      if (s == null || en == null) continue;
      final a = _dateOnly(s);
      final b = _dateOnly(en);
      final rowStart = b.isBefore(a) ? b : a;
      final rowEnd = b.isBefore(a) ? a : b;
      final overlaps =
          !selected.end.isBefore(rowStart) && !selected.start.isAfter(rowEnd);
      if (overlaps) return e;
    }
    return null;
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  String _formatDate(DateTime d) {
    final x = d.toLocal();
    return '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
  }

  /// [calculate-days] returns full-day counts for the range; half-day leave is half that amount.
  String _formatHalfDayWorkingAmount(int fullDayCount) {
    final v = fullDayCount * 0.5;
    if (v == v.roundToDouble()) {
      return v.toInt().toString();
    }
    return v.toString();
  }

  void _scheduleWorkingDaysCalc() {
    _workingDaysDebounce?.cancel();
    _workingDaysDebounce = Timer(const Duration(milliseconds: 450), () {
      _recalcWorkingDays();
    });
  }

  Future<void> _recalcWorkingDays() async {
    DateTime? start;
    DateTime? end;

    switch (_durationMode) {
      case LeaveApplyDurationMode.singleDay:
      case LeaveApplyDurationMode.halfDay:
        if (_leaveDate == null) {
          if (mounted) setState(() => _workingDays = null);
          return;
        }
        start = _leaveDate;
        end = _leaveDate;
      case LeaveApplyDurationMode.multipleDays:
        if (_rangeStart == null || _rangeEnd == null) {
          if (mounted) setState(() => _workingDays = null);
          return;
        }
        start = _rangeStart;
        end = _rangeEnd;
        if (end!.isBefore(start!)) {
          if (mounted) setState(() => _workingDays = null);
          return;
        }
    }

    if (start == null || end == null) return;

    if (mounted) {
      setState(() {
        _workingDaysLoading = true;
      });
    }
    try {
      final days = await ref
          .read(leaveProvider.notifier)
          .calculateWorkingDays(startDate: start, endDate: end);
      if (mounted) {
        final nextMessage = days == 0
            ? (_durationMode == LeaveApplyDurationMode.multipleDays
                  ? 'Selected date range is fully holiday/weekend for your assigned shift. Please choose working days.'
                  : 'Selected date is a holiday/weekend for your assigned shift. Please choose a working day.')
            : null;
        setState(() {
          _workingDays = days;
          _workingDaysLoading = false;
          _nonWorkingDayMessage = nextMessage;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _workingDays = null;
          _workingDaysLoading = false;
          _nonWorkingDayMessage = null;
        });
      }
    }
  }

  Future<void> _pickLeaveDate() async {
    final now = DateTime.now();
    final initial = _leaveDate ?? now;
    final d = await showBlurDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (d != null) {
      setState(() {
        _leaveDate = _dateOnly(d);
        _nonWorkingDayMessage = null;
      });
      _scheduleWorkingDaysCalc();
    }
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final initialStart = _rangeStart ?? now;
    final initialEnd = _rangeEnd ?? initialStart;
    final range = await showBlurDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
    );
    if (range != null) {
      setState(() {
        _rangeStart = _dateOnly(range.start);
        _rangeEnd = _dateOnly(range.end);
        _nonWorkingDayMessage = null;
      });
      _scheduleWorkingDaysCalc();
    }
  }

  Future<void> _pickAttachment() async {
    final r = await FilePicker.platform.pickFiles(
      withData: true,
      type: FileType.custom,
      allowedExtensions: _kAllowedAttachmentExts,
    );
    if (r == null || r.files.isEmpty) return;
    final f = r.files.first;
    final bytes = f.bytes;
    if (bytes == null) return;
    final dataUrl = _buildDataUrlForFile(f.name, bytes);
    if (dataUrl == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unsupported file type. Use PDF/JPG/JPEG/PNG/SVG.'),
        ),
      );
      return;
    }
    setState(() {
      _attachmentFileName = f.name;
      _attachmentData = dataUrl;
    });
  }

  String? _buildDataUrlForFile(String fileName, List<int> bytes) {
    final ext = fileName.split('.').last.toLowerCase().trim();
    final mime = switch (ext) {
      'pdf' => 'application/pdf',
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'svg' => 'image/svg+xml',
      _ => '',
    };
    if (mime.isEmpty) return null;
    final b64 = base64Encode(bytes);
    return 'data:$mime;base64,$b64';
  }

  void _onDurationModeChanged(LeaveApplyDurationMode mode) {
    setState(() {
      _durationMode = mode;
      if (mode == LeaveApplyDurationMode.halfDay) {
        // Must not stay null: chips may not report selection on some Flutter builds.
        _halfDayPart = LeaveHalfDayPart.firstHalf;
      } else {
        _halfDayPart = null;
      }
      _workingDays = null;
      _nonWorkingDayMessage = null;
    });
    _scheduleWorkingDaysCalc();
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);

    final leaveState = ref.read(leaveProvider);
    if (!_canSubmit(leaveState)) {
      if (_existingLeavesLoading) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Checking your existing leave dates…')),
        );
        return;
      }
      if (_existingLeavesError != null) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Could not validate existing leave dates: $_existingLeavesError',
            ),
          ),
        );
        return;
      }
      final overlap = _hasDateOverlapWithExistingLeave();
      if (overlap != null) {
        final startTxt = overlap.startDate == null
            ? ''
            : _formatDate(_dateOnly(overlap.startDate!));
        final endRaw = overlap.endDate ?? overlap.startDate;
        final endTxt = endRaw == null ? '' : _formatDate(_dateOnly(endRaw));
        final rangeText = startTxt.isEmpty
            ? 'an existing leave'
            : (startTxt == endTxt ? startTxt : '$startTxt to $endTxt');
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'You already have a leave on $rangeText (${overlap.status}). '
              'Choose different date(s).',
            ),
          ),
        );
        return;
      }
      if (leaveState.balancesLoading) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Loading your leave balance…')),
        );
        return;
      }
      if (leaveState.balancesError != null) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Could not verify leave balance: ${leaveState.balancesError}',
            ),
          ),
        );
        return;
      }
      if (_leaveTypeId == null || _leaveTypeId!.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Select a leave type.'),
          ),
        );
        return;
      }
      if (_selectedPeriodHasNoWorkingDay) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              _nonWorkingDayMessage ??
                  'Selected date is holiday/weekend for your assigned shift.',
            ),
          ),
        );
        return;
      }
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Select dates and wait for working days to finish calculating.',
          ),
        ),
      );
      return;
    }

    late final DateTime start;
    late final DateTime end;

    if (_durationMode == LeaveApplyDurationMode.singleDay) {
      if (_leaveDate == null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Select leave date')),
        );
        return;
      }
      start = _leaveDate!;
      end = _leaveDate!;
    } else if (_durationMode == LeaveApplyDurationMode.halfDay) {
      if (_leaveDate == null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Select leave date')),
        );
        return;
      }
      start = _leaveDate!;
      end = _leaveDate!;
    } else {
      if (_rangeStart == null || _rangeEnd == null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Select start and end dates')),
        );
        return;
      }
      start = _rangeStart!;
      end = _rangeEnd!;
      if (end.isBefore(start)) {
        messenger.showSnackBar(
          const SnackBar(content: Text('End date must be on or after start')),
        );
        return;
      }
    }

    final reason = _reasonCtrl.text.trim();

    setState(() => _submitting = true);
    try {
      await ref
          .read(leaveProvider.notifier)
          .applyLeave(
            leaveTypeId: _leaveTypeId!,
            startDate: start,
            endDate: end,
            reason: reason.isEmpty ? null : reason,
            durationMode: _durationMode,
            halfDayPart: _durationMode == LeaveApplyDurationMode.halfDay
                ? (_halfDayPart ?? LeaveHalfDayPart.firstHalf)
                : null,
            attachmentFileName: _attachmentFileName,
            attachmentData: _attachmentData,
          );
      if (mounted) {
        HapticFeedback.mediumImpact();
        setState(() {
          _submitting = false;
          _celebrating = true;
        });
        _confettiController.play();
        await Future.delayed(const Duration(milliseconds: 2800));
        if (mounted) nav.pop();
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted && !_celebrating) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textSecondary = ModuleCardFace.subtitle(dark);
    final leaveState = ref.watch(leaveProvider);
    final types = leaveState.types;
    final typesLoading = leaveState.typesLoading;
    final cs = Theme.of(context).colorScheme;

    ref.listen<LeaveState>(leaveProvider, (prev, next) {
      if (prev?.balancesLoading == true && !next.balancesLoading && mounted) {
        final id = _leaveTypeId;
        if (id != null) {
          final b = _balanceForType(id, next.myBalances);
          if (b == null || b <= 0) {
            setState(() => _leaveTypeId = null);
          }
        }
      }
    });

    final loadingBalances =
        leaveState.balancesLoading && leaveState.myBalances.isEmpty;
    final attachmentName = _attachmentFileName;
    final hasAttachment = attachmentName != null && attachmentName.isNotEmpty;

    return CelebrationShell(
      celebrating: _celebrating,
      confettiController: _confettiController,
      title: 'Request sent!',
      message: 'Your leave request was submitted.',
      icon: Icons.event_available_rounded,
      child: OpsFormScaffold(
      atmosphere: ModuleKind.leave,
        title: 'New Leave',
        subtitle: 'Request time off',
        heroColor: cs.secondary,
        submitLabel: 'Submit request',
        submitLoading: _submitting,
        submitEnabled: !_celebrating && _canSubmit(leaveState),
        onSubmit: _submit,
        body: ListView(
          shrinkWrap: OpsFormSheetScope.isSheet(context),
          primary: OpsFormSheetScope.isSheet(context) ? false : null,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            if (leaveState.balancesError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: OpsAlertCard(
                  title: leaveState.balancesError!,
                  icon: Icons.error_outline,
                  accentColor: Theme.of(context).colorScheme.error,
                ),
              ),
            OpsComposer(
              children: [
                if (typesLoading && types.isEmpty)
                  Row(
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Loading leave types…',
                        style: TextStyle(fontSize: 13, color: textSecondary),
                      ),
                    ],
                  )
                else if (types.isEmpty)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'No leave types returned from the server.',
                          style: TextStyle(color: textSecondary, fontSize: 13),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            ref.read(leaveProvider.notifier).loadTypes(),
                        child: const Text('Retry'),
                      ),
                    ],
                  )
                else
                  OpsCapsuleWrap(
                    children: [
                      OpsMenuCapsule<String>(
                        icon: Icons.event_available_outlined,
                        label: 'Type',
                        value: _leaveTypeId,
                        filled: _leaveTypeId != null,
                        onChanged: (v) => setState(() => _leaveTypeId = v),
                        options: types.map((t) {
                          final bal = _balanceForType(
                            t.id,
                            leaveState.myBalances,
                          );
                          final left = bal ?? 0;
                          return OpsMenuOption(
                            value: t.id,
                            label: t.name,
                            menuLabel: loadingBalances
                                ? t.name
                                : '${t.name} · ${_fmtBalance(left)} ${left == 1 ? 'day' : 'days'} left',
                          );
                        }).toList(),
                      ),
                      OpsMenuCapsule<LeaveApplyDurationMode>(
                        icon: Icons.timelapse_rounded,
                        label: 'Length',
                        value: _durationMode,
                        onChanged: _onDurationModeChanged,
                        options: LeaveApplyDurationMode.values
                            .map(
                              (m) => OpsMenuOption(value: m, label: m.label),
                            )
                            .toList(),
                      ),
                      if (_durationMode == LeaveApplyDurationMode.singleDay ||
                          _durationMode == LeaveApplyDurationMode.halfDay)
                        OpsCapsule(
                          icon: Icons.calendar_today_rounded,
                          label: 'Date',
                          value: _leaveDate == null
                              ? 'Choose'
                              : _formatDate(_leaveDate!),
                          filled: _leaveDate != null,
                          onTap: _pickLeaveDate,
                        ),
                      if (_durationMode == LeaveApplyDurationMode.halfDay)
                        OpsMenuCapsule<LeaveHalfDayPart>(
                          icon: Icons.wb_twilight_rounded,
                          label: 'Half',
                          value: _halfDayPart,
                          onChanged: (p) => setState(() => _halfDayPart = p),
                          options: LeaveHalfDayPart.values
                              .map(
                                (p) => OpsMenuOption(value: p, label: p.label),
                              )
                              .toList(),
                        ),
                      if (_durationMode == LeaveApplyDurationMode.multipleDays)
                        OpsCapsule(
                          icon: Icons.date_range_rounded,
                          label: 'Range',
                          value: _rangeStart == null || _rangeEnd == null
                              ? 'Choose'
                              : '${_formatDate(_rangeStart!)} → ${_formatDate(_rangeEnd!)}',
                          filled: _rangeStart != null && _rangeEnd != null,
                          onTap: _pickDateRange,
                        ),
                      if (_workingDaysLoading || _workingDays != null)
                        OpsCapsule(
                          icon: Icons.work_outline_rounded,
                          label: 'Days',
                          value: _workingDaysLoading
                              ? '…'
                              : (_durationMode == LeaveApplyDurationMode.halfDay
                                  ? _formatHalfDayWorkingAmount(_workingDays!)
                                  : '$_workingDays'),
                          filled: _workingDays != null,
                        ),
                      if (hasAttachment)
                        PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          onSelected: (action) {
                            if (action == 'replace') {
                              _pickAttachment();
                            } else {
                              setState(() {
                                _attachmentFileName = null;
                                _attachmentData = null;
                              });
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'replace',
                              child: Text('Replace'),
                            ),
                            PopupMenuItem(
                              value: 'remove',
                              child: Text('Remove'),
                            ),
                          ],
                          child: OpsCapsule(
                            icon: Icons.attach_file_rounded,
                            label: 'File',
                            value: attachmentName,
                            filled: true,
                            menu: true,
                          ),
                        )
                      else
                        OpsCapsule(
                          icon: Icons.attach_file_rounded,
                          label: 'File',
                          value: 'Optional',
                          onTap: _pickAttachment,
                        ),
                    ],
                  ),
                Builder(
                  builder: (context) {
                    final notes = <Widget>[];
                    if (_nonWorkingDayMessage != null) {
                      notes.add(Text(
                        _nonWorkingDayMessage!,
                        style: TextStyle(
                          fontSize: 13,
                          color: cs.error,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ));
                    }
                    final warn = StatusInk.foreground(
                      Theme.of(context).brightness == Brightness.dark,
                      StatusTone.warn,
                    );
                    if (_existingLeavesError != null) {
                      notes.add(Text(
                        'Could not check overlap: $_existingLeavesError',
                        style: TextStyle(
                          fontSize: 12,
                          color: warn,
                        ),
                      ));
                    }
                    final overlap = _hasDateOverlapWithExistingLeave();
                    if (overlap != null) {
                      final startTxt = overlap.startDate == null
                          ? ''
                          : _formatDate(_dateOnly(overlap.startDate!));
                      final endRaw = overlap.endDate ?? overlap.startDate;
                      final endTxt =
                          endRaw == null ? '' : _formatDate(_dateOnly(endRaw));
                      final rangeText = startTxt.isEmpty
                          ? 'an existing leave period'
                          : (startTxt == endTxt
                              ? startTxt
                              : '$startTxt to $endTxt');
                      notes.add(Text(
                        'Overlaps $rangeText (${overlap.status}).',
                        style: TextStyle(
                          fontSize: 13,
                          color: cs.error,
                          height: 1.35,
                        ),
                      ));
                    }
                    if (leaveState.balancesError == null &&
                        !leaveState.balancesLoading &&
                        _leaveTypeId != null &&
                        _leaveTypeId!.isNotEmpty &&
                        _datesComplete() &&
                        _workingDays != null) {
                      final bal = _balanceForType(
                        _leaveTypeId!,
                        leaveState.myBalances,
                      );
                      final need = _requestedLeaveDays();
                      if (bal != null && need > bal + 1e-9) {
                        notes.add(Text(
                          'Needs ${_fmtBalance(need)} day(s). ${_fmtBalance(bal)} left. Extra days count as additional leave.',
                          style: TextStyle(
                            fontSize: 13,
                            color: warn,
                            height: 1.35,
                          ),
                        ));
                      }
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < notes.length; i++) ...[
                          notes[i],
                          const SizedBox(height: 8),
                        ],
                        OpsComposerNote(
                          controller: _reasonCtrl,
                          hint: 'Why you need this leave',
                          maxLines: 3,
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}










