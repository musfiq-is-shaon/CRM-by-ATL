import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/design_tokens.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';

/// `PATCH /api/users/me` — name & phone (Postman: Update me).
class EditProfilePage extends ConsumerStatefulWidget {
  const EditProfilePage({super.key});

  @override
  ConsumerState<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends ConsumerState<EditProfilePage> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  bool _saving = false;
  bool _seeded = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    _phone = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    final u = ref.read(authProvider).user;
    _name.text = u?.name ?? '';
    _phone.text = u?.phone ?? '';
    _seeded = true;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Name is required')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(authProvider.notifier).updateProfile(
            name: name,
            phone: _phone.text.trim(),
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      final err = ref.read(authProvider).error;
      if (mounted && err != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);

    if (auth.user == null &&
        (auth.status == AuthStatus.loading ||
            auth.status == AuthStatus.initial)) {
      return OpsModuleScaffold(
      atmosphere: ModuleKind.settings,
        title: 'Edit profile',
        body: const ProfileSkeleton(),
      );
    }

    return OpsFormScaffold(
      atmosphere: ModuleKind.settings,
      title: 'Edit profile',
      subtitle: 'Name & phone',
      submitLabel: 'Save profile',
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
          OpsFormSection(
            title: 'About you',
            children: [
              TextField(
                scrollPadding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
                ),
                onTapOutside: (_) =>
                    FocusManager.instance.primaryFocus?.unfocus(),
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: AppSpacing.formFieldGap),
              TextField(
                scrollPadding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
                ),
                onTapOutside: (_) =>
                    FocusManager.instance.primaryFocus?.unfocus(),
                controller: _phone,
                decoration: const InputDecoration(
                  labelText: 'Phone',
                  hintText: 'Optional',
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Email and role are managed by an admin.',
                style: AppTypography.caption(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
