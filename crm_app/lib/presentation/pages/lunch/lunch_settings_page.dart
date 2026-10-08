import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/utils/friendly_error_message.dart';
import '../../providers/lunch_provider.dart';
import '../../widgets/crm_button.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/crm_text_field.dart';
import '../../widgets/error_widget.dart' as app_widgets;
import '../../widgets/loading_widget.dart';
import '../../../data/models/lunch_model.dart';

class LunchSettingsPage extends ConsumerStatefulWidget {
  const LunchSettingsPage({super.key, this.embedded = false});

  /// Hub tab is already "Settings" — hide the inner heading.
  final bool embedded;

  @override
  ConsumerState<LunchSettingsPage> createState() => _LunchSettingsPageState();
}

class _LunchSettingsPageState extends ConsumerState<LunchSettingsPage> {
  final _costCtrl = TextEditingController();
  bool _allowVoteChange = true;
  bool _loaded = false;
  bool _saving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loaded = false;
      _loadError = null;
    });
    try {
      await ref.read(lunchProvider.notifier).loadSettings();
      if (!mounted) return;
      final lunch = ref.read(lunchProvider);
      final s = lunch.settings;
      if (s == null) {
        setState(() {
          _loaded = true;
          _loadError = friendlyErrorMessage(
            lunch.error ?? 'Could not load lunch settings.',
          );
        });
        return;
      }
      setState(() {
        _costCtrl.text = s.defaultCostAmount?.toString() ?? '';
        _allowVoteChange = s.allowVoteChange;
        _loaded = true;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loaded = true;
        _loadError = friendlyErrorMessage(e);
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final settings = LunchSettings(
        defaultCostAmount: num.tryParse(_costCtrl.text.trim()),
        allowVoteChange: _allowVoteChange,
      );
      await ref.read(lunchProvider.notifier).saveSettings(settings);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Settings saved')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _costCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);

    if (!_loaded) {
      return const SettingsFormSkeleton();
    }

    if (_loadError != null) {
      return app_widgets.ErrorWidget(
        message: _loadError!,
        onRetry: _load,
      );
    }

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: AppThemeColors.pagePaddingAll,
              children: [
                if (!widget.embedded) ...[
                  Text(
                    'Settings',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                CRMCard(
                  padding: const EdgeInsets.all(18),
                  child: CRMTextField(
                    controller: _costCtrl,
                    label: 'Default cost (${AppConstants.currencySymbol})',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(height: 12),
                CRMCard(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    title: const Text(
                      'Allow vote changes',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                    ),
                    subtitle: Text(
                      'When on, employees can change their lunch choice after they vote.',
                      style: TextStyle(color: textSecondary, height: 1.35),
                    ),
                    value: _allowVoteChange,
                    onChanged: (v) => setState(() => _allowVoteChange = v),
                  ),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: CRMButton(
              text: _saving ? 'Saving…' : 'Save settings',
              icon: Icons.save_outlined,
              onPressed: _saving ? null : _save,
            ),
          ),
        ),
      ],
    );
  }
}
