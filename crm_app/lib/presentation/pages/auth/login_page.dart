import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/crm_button.dart';
import '../../widgets/crm_text_field.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../widgets/matte_glass.dart';
import 'forgot_password_page.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _obscurePassword = true;
  bool _rememberMe = false;
  List<SavedLoginAccount> _savedAccounts = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSavedAccounts());
  }

  Future<void> _loadSavedAccounts() async {
    final list = await ref.read(storageServiceProvider).getSavedAccounts();
    if (!mounted) return;
    setState(() => _savedAccounts = list);
  }

  void _applySavedAccount(SavedLoginAccount account) {
    setState(() {
      _rememberMe = true;
      _emailController.text = account.email;
      _passwordController.text = account.password;
    });
    ref.read(authProvider.notifier).clearError();
    _passwordFocus.requestFocus();
  }

  /// Places a server message under email or password when the text says which.
  ({String? email, String? password}) _splitLoginError(String? raw) {
    if (raw == null) return (email: null, password: null);
    final message = raw.trim().isEmpty
        ? 'Could not sign in. Check your email and password.'
        : raw.trim();
    final lower = message.toLowerCase();
    final mentionsEmail = lower.contains('email') || lower.contains('e-mail');
    final mentionsPassword =
        lower.contains('password') || lower.contains('credential');
    final session = lower.contains('session');
    if ((mentionsEmail || session) && !mentionsPassword) {
      return (email: message, password: null);
    }
    return (email: null, password: message);
  }

  @override
  void dispose() {
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (_formKey.currentState?.validate() ?? false) {
      await ref.read(authProvider.notifier).login(
            email: _emailController.text.trim(),
            password: _passwordController.text,
            rememberMe: _rememberMe,
          );
    }
  }

  void _onCredentialsChanged() {
    ref.read(authProvider.notifier).clearError();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final showLoginWarning =
        authState.error != null && authState.status == AuthStatus.unauthenticated;
    final fieldError = showLoginWarning
        ? _splitLoginError(authState.error)
        : (email: null, password: null);

    return Scaffold(
      backgroundColor: MatteBackdrop.colorsFor(context, ModuleKind.auth).first,
      body: MatteBackdrop(
        colors: MatteBackdrop.colorsFor(context, ModuleKind.auth),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.xxl,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppSpacing.lg),
                  Center(
                    child: GlassSurface(
                      forceDark: true,
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                      child: const SizedBox(
                        width: 72,
                        height: 72,
                        child: Icon(
                          Icons.grid_view_rounded,
                          color: AppColors.darkTextPrimary,
                          size: 36,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'CRM',
                    textAlign: TextAlign.center,
                    style: AppTypography.screenTitle(context)?.copyWith(
                      color: textPrimary,
                      fontSize: 36,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Sign in to your workspace',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: textPrimary.withValues(alpha: 0.7),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  GlassSurface(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      if (_savedAccounts.isNotEmpty) ...[
                        Text(
                          'Saved accounts',
                          style: textTheme.labelMedium?.copyWith(
                            color: textPrimary.withValues(alpha: 0.7),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final account in _savedAccounts.reversed)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ActionChip(
                                    avatar: Icon(
                                      Icons.person_outline,
                                      size: 18,
                                      color: colorScheme.primary,
                                    ),
                                    label: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 200,
                                      ),
                                      child: Text(
                                        account.email,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    backgroundColor: _emailController.text
                                                .trim()
                                                .toLowerCase() ==
                                            account.email.toLowerCase()
                                        ? colorScheme.primary.withValues(
                                            alpha: 0.16,
                                          )
                                        : null,
                                    onPressed: () =>
                                        _applySavedAccount(account),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      CRMTextField(
                        label: 'Email',
                        hint: 'Enter your email',
                        controller: _emailController,
                        focusNode: _emailFocus,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        prefixIcon: const Icon(Icons.email_outlined),
                        disableAutofill: true,
                        onChanged: (_) => _onCredentialsChanged(),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter your email';
                          }
                          if (!value.contains('@')) {
                            return 'Please enter a valid email';
                          }
                          return null;
                        },
                      ),
                      if (fieldError.email != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          fieldError.email!,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.error,
                            height: 1.3,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      CRMTextField(
                        label: 'Password',
                        hint: 'Enter your password',
                        controller: _passwordController,
                        focusNode: _passwordFocus,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        prefixIcon: const Icon(Icons.lock_outlined),
                        disableAutofill: true,
                        onChanged: (_) => _onCredentialsChanged(),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter your password';
                          }
                          if (value.length < 6) {
                            return 'Password must be at least 6 characters';
                          }
                          return null;
                        },
                        onSubmitted: (_) => _handleLogin(),
                      ),
                      if (fieldError.password != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          fieldError.password!,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.error,
                            height: 1.3,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () {
                          setState(() {
                            _rememberMe = !_rememberMe;
                          });
                        },
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              SizedBox(
                                height: 24,
                                width: 24,
                                child: Checkbox(
                                  value: _rememberMe,
                                  onChanged: (v) {
                                    setState(() {
                                      _rememberMe = v ?? false;
                                    });
                                  },
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Remember this account on this device',
                                  style: textTheme.bodyMedium?.copyWith(
                                        color: textPrimary,
                                      ) ??
                                      TextStyle(
                                        fontSize: 14,
                                        color: textPrimary,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              AppPageRoute(
                                builder: (context) =>
                                    const ForgotPasswordPage(),
                              ),
                            );
                          },
                          child: Text(
                            'Forgot password',
                            style: TextStyle(color: colorScheme.primary),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      CRMButton(
                        text: 'Login',
                        loadingText: 'Signing in…',
                        isFullWidth: true,
                        isLoading: authState.status == AuthStatus.loading,
                        onPressed: _handleLogin,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}
