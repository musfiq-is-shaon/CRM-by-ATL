import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../data/models/leave_model.dart';
import '../../../data/repositories/leave_repository.dart';
import '../../providers/leave_provider.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';

class LeaveEditPage extends ConsumerStatefulWidget {
  const LeaveEditPage({super.key, required this.leaveId});

  final String leaveId;

  @override
  ConsumerState<LeaveEditPage> createState() => _LeaveEditPageState();
}

class _LeaveEditPageState extends ConsumerState<LeaveEditPage> {
  String? _leaveTypeId;
  LeaveApplyDurationMode _durationMode = LeaveApplyDurationMode.singleDay;
  DateTime? _leaveDate;
  DateTime? _rangeStart;
  DateTime? _rangeEnd;
  LeaveHalfDayPart? _halfDayPart;
  final _reasonCtrl = TextEditingController();
  bool _loading = true;
  bool _submitting = false;
  String? _loadError;
  String? _attachmentFileName;
  String? _attachmentData;
  String? _savedAttachmentFileName;
  num? _knownWorkingDays;
  DateTime? _knownStart;
  DateTime? _knownEnd;

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  static DateTime _dateOnly(DateTime d) =>
      DateTime(d.year, d.month, d.day);

  String _formatDate(DateTime d) {
    final x = d.toLocal();
    return '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadEntry();
      ref.read(leaveProvider.notifier).loadTypes();
    });
  }

  Future<void> _loadEntry() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final repo = ref.read(leaveRepositoryProvider);
      final e = await repo.getLeaveById(widget.leaveId);
      DateTime? start = e.startDate;
      DateTime? end = e.endDate;
      if (start != null) start = _dateOnly(start);
      if (end != null) end = _dateOnly(end);

      LeaveApplyDurationMode mode =
          LeaveApplyDurationMode.fromApiValue(e.durationType) ??
              LeaveApplyDurationMode.singleDay;
      if (e.durationType == null &&
          start != null &&
          end != null &&
          (start.year != end.year ||
              start.month != end.month ||
              start.day != end.day)) {
        mode = LeaveApplyDurationMode.multipleDays;
      } else if (e.durationType == null && e.isHalfDay == true) {
        mode = LeaveApplyDurationMode.halfDay;
      }

      if (!mounted) return;
      setState(() {
        _leaveTypeId = e.leaveTypeId;
        _durationMode = mode;
        _halfDayPart = LeaveHalfDayPart.fromApiValue(e.halfDayPart);
        if (mode == LeaveApplyDurationMode.multipleDays) {
          _rangeStart = start;
          _rangeEnd = end;
          _leaveDate = null;
        } else {
          _leaveDate = start;
          _rangeStart = null;
          _rangeEnd = null;
        }
        _reasonCtrl.text = e.reason ?? '';
        _attachmentFileName = e.attachmentFileName;
        _savedAttachmentFileName = e.attachmentFileName;
        _attachmentData = null;
        _knownWorkingDays = e.workingDays;
        _knownStart = start;
        _knownEnd = end ?? start;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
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
    if (d != null) setState(() => _leaveDate = _dateOnly(d));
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
      });
    }
  }

  Future<void> _pickAttachment() async {
    final r = await FilePicker.platform.pickFiles(withData: true);
    if (r == null || r.files.isEmpty) return;
    final f = r.files.first;
    final bytes = f.bytes;
    if (bytes == null) return;
    setState(() {
      _attachmentFileName = f.name;
      _attachmentData = base64Encode(bytes);
    });
  }

  void _onDurationModeChanged(LeaveApplyDurationMode mode) {
    setState(() {
      _durationMode = mode;
      if (mode == LeaveApplyDurationMode.halfDay) {
        _halfDayPart = _halfDayPart ?? LeaveHalfDayPart.firstHalf;
      } else {
        _halfDayPart = null;
      }
    });
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);

    if (_leaveTypeId == null || _leaveTypeId!.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Select a leave type')),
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
      await ref.read(leaveProvider.notifier).updateLeave(
            leaveId: widget.leaveId,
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
        messenger.showSnackBar(
          const SnackBar(content: Text('Leave updated')),
        );
        nav.pop();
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
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final types = ref.watch(leaveProvider.select((s) => s.types));
    final balances = ref.watch(leaveProvider.select((s) => s.myBalances));
    final cs = Theme.of(context).colorScheme;

    if (_loading) {
      return OpsFormScaffold(
      atmosphere: ModuleKind.leave,
        title: 'Edit leave',
        subtitle: 'Loading…',
        heroColor: cs.secondary,
        submitLabel: 'Save changes',
        submitEnabled: false,
        onSubmit: null,
        body: const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: FormSkeleton(fieldCount: 5),
        ),
      );
    }

    if (_loadError != null) {
      return OpsFormScaffold(
      atmosphere: ModuleKind.leave,
        title: 'Edit leave',
        subtitle: 'Could not load',
        heroColor: cs.secondary,
        submitLabel: 'Save changes',
        submitEnabled: false,
        onSubmit: null,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_loadError!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(onPressed: _loadEntry, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
    }

    String? daysLeft(String typeId) {
      for (final row in balances) {
        if (row.leaveTypeId != typeId) continue;
        final n = row.remainingDays ?? 0;
        final text = n == n.roundToDouble()
            ? n.round().toString()
            : n.toStringAsFixed(1);
        return '$text ${n == 1 ? 'day' : 'days'} left';
      }
      return null;
    }

    final datesMatchLoaded = _knownStart != null &&
        _knownEnd != null &&
        ((_durationMode == LeaveApplyDurationMode.multipleDays &&
                _rangeStart == _knownStart &&
                _rangeEnd == _knownEnd) ||
            (_durationMode != LeaveApplyDurationMode.multipleDays &&
                _leaveDate == _knownStart &&
                _knownStart == _knownEnd));

    final typeList = types.isNotEmpty
        ? types
        : (_leaveTypeId != null
            ? [
                LeaveTypeOption(
                  id: _leaveTypeId!,
                  name: _leaveTypeId!,
                ),
              ]
            : <LeaveTypeOption>[]);

    return OpsFormScaffold(
      atmosphere: ModuleKind.leave,
      title: 'Edit leave',
      subtitle: 'Update your request',
      heroColor: cs.secondary,
      submitLabel: 'Save changes',
      submitLoading: _submitting,
      onSubmit: _submit,
      body: ListView(
        shrinkWrap: OpsFormSheetScope.isSheet(context),
        primary: OpsFormSheetScope.isSheet(context) ? false : null,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          OpsComposer(
            children: [
              if (typeList.isEmpty)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'No leave types loaded.',
                        style: TextStyle(color: textSecondary, fontSize: 13),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          ref.read(leaveProvider.notifier).loadTypes(),
                      child: const Text('Refresh'),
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
                      options: typeList
                          .map(
                            (t) => OpsMenuOption(
                              value: t.id,
                              label: t.name,
                              menuLabel: daysLeft(t.id) == null
                                  ? t.name
                                  : '${t.name} · ${daysLeft(t.id)}',
                            ),
                          )
                          .toList(),
                    ),
                    OpsMenuCapsule<LeaveApplyDurationMode>(
                      icon: Icons.timelapse_rounded,
                      label: 'Length',
                      value: _durationMode,
                      onChanged: _onDurationModeChanged,
                      options: LeaveApplyDurationMode.values
                          .map((m) => OpsMenuOption(value: m, label: m.label))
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
                            .map((p) => OpsMenuOption(value: p, label: p.label))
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
                    if (datesMatchLoaded && _knownWorkingDays != null)
                      OpsCapsule(
                        icon: Icons.work_outline_rounded,
                        label: 'Days',
                        value: '$_knownWorkingDays',
                        filled: true,
                      ),
                    if (_attachmentFileName != null &&
                        _attachmentFileName!.isNotEmpty)
                      PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        onSelected: (action) {
                          if (action == 'replace') {
                            _pickAttachment();
                          } else {
                            setState(() {
                              if (_attachmentData != null) {
                                _attachmentFileName = _savedAttachmentFileName;
                                _attachmentData = null;
                              } else {
                                _attachmentFileName = null;
                                _attachmentData = null;
                              }
                            });
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 'replace', child: Text('Replace')),
                          PopupMenuItem(value: 'remove', child: Text('Remove')),
                        ],
                        child: OpsCapsule(
                          icon: Icons.attach_file_rounded,
                          label: 'File',
                          value: _attachmentFileName!,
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
              OpsComposerNote(
                controller: _reasonCtrl,
                hint: 'Why you need this leave',
                maxLines: 3,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
