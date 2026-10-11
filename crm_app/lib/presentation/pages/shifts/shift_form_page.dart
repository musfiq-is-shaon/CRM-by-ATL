import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../data/models/shift_model.dart';
import '../../providers/shift_provider.dart';
import '../../widgets/ops/ops.dart';

/// Create or edit a shift (admin).
class ShiftFormPage extends ConsumerStatefulWidget {
  const ShiftFormPage({super.key, this.existing});

  final WorkShift? existing;

  @override
  ConsumerState<ShiftFormPage> createState() => _ShiftFormPageState();
}

class _ShiftFormPageState extends ConsumerState<ShiftFormPage> {
  late final TextEditingController _name;
  late final TextEditingController _start;
  late final TextEditingController _end;
  late final TextEditingController _grace;
  late Set<int> _weekendDays;
  bool _saving = false;

  static const _dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _start = TextEditingController(text: e?.startTime ?? '09:00');
    _end = TextEditingController(text: e?.endTime ?? '18:00');
    _grace = TextEditingController(
      text: e != null ? '${e.gracePeriod}' : '15',
    );
    _weekendDays = e != null && e.weekendDays.isNotEmpty
        ? e.weekendDays.toSet()
        : {5, 6};
  }

  @override
  void dispose() {
    _name.dispose();
    _start.dispose();
    _end.dispose();
    _grace.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a shift name')),
      );
      return;
    }
    final start = _start.text.trim();
    final end = _end.text.trim();
    if (start.isEmpty || end.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter start and end times (HH:mm)')),
      );
      return;
    }
    final grace = int.tryParse(_grace.text.trim()) ?? 0;
    final sortedDays = _weekendDays.toList()..sort();
    final existing = widget.existing;
    final draft = WorkShift(
      id: existing?.id ?? '',
      name: name,
      startTime: start,
      endTime: end,
      weekendDays: sortedDays,
      gracePeriod: grace,
      employeeIds: existing?.employeeIds ?? const [],
    );

    setState(() => _saving = true);
    try {
      if (existing != null && existing.id.isNotEmpty) {
        await ref.read(shiftProvider.notifier).updateShift(existing.id, draft);
      } else {
        await ref.read(shiftProvider.notifier).createShift(draft);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  TimeOfDay _initialTime(String raw) {
    final parts = raw.split(':');
    if (parts.length >= 2) {
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);
      if (hour != null && minute != null) {
        return TimeOfDay(
          hour: hour.clamp(0, 23),
          minute: minute.clamp(0, 59),
        );
      }
    }
    return const TimeOfDay(hour: 9, minute: 0);
  }

  String _hhmm(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Future<void> _pickTime(TextEditingController controller) async {
    final picked = await showBlurTimePicker(
      context: context,
      initialTime: _initialTime(controller.text),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null) return;
    setState(() => controller.text = _hhmm(picked));
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null && widget.existing!.id.isNotEmpty;

    return OpsFormScaffold(
      atmosphere: ModuleKind.shifts,
      title: isEdit ? 'Edit Shift' : 'New Shift',
      subtitle: 'Schedule template',
      submitLabel: 'Save',
      submitLoading: _saving,
      onSubmit: _save,
      body: ListView(
        shrinkWrap: OpsFormSheetScope.isSheet(context),
        primary: OpsFormSheetScope.isSheet(context) ? false : null,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.pagePadding,
          AppSpacing.md,
          AppSpacing.pagePadding,
          AppSpacing.xxl,
        ),
        children: [
          OpsComposer(
            children: [
              OpsComposerTitle(
                controller: _name,
                hint: 'Shift name',
                textCapitalization: TextCapitalization.words,
              ),
              OpsCapsuleWrap(
                children: [
                  OpsCapsule(
                    icon: Icons.schedule_rounded,
                    label: 'Start',
                    value: _start.text.isEmpty ? 'Choose' : _start.text,
                    filled: _start.text.isNotEmpty,
                    onTap: () => _pickTime(_start),
                  ),
                  OpsCapsule(
                    icon: Icons.schedule_outlined,
                    label: 'End',
                    value: _end.text.isEmpty ? 'Choose' : _end.text,
                    filled: _end.text.isNotEmpty,
                    onTap: () => _pickTime(_end),
                  ),
                  OpsInlineCapsule(
                    icon: Icons.timer_outlined,
                    label: 'Grace',
                    controller: _grace,
                    hint: 'min',
                    keyboardType: TextInputType.number,
                  ),
                  for (var i = 0; i < 7; i++)
                    OpsCapsule(
                      icon: Icons.weekend_outlined,
                      label: _dayLabels[i],
                      value: _weekendDays.contains(i) ? 'Weekend' : 'Work',
                      filled: _weekendDays.contains(i),
                      onTap: () {
                        setState(() {
                          if (_weekendDays.contains(i)) {
                            _weekendDays.remove(i);
                          } else {
                            _weekendDays.add(i);
                          }
                        });
                      },
                    ),
                ],
              ),
              if (isEdit) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Employee IDs are updated when you assign people from the shift list.',
                  style: AppTypography.caption(context),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
