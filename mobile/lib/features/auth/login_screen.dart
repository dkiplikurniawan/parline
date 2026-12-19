import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:parline/core/app_state.dart';
import 'package:parline/core/network/api_exception.dart';
import 'package:parline/core/network/mock_backend.dart';
import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/banners.dart';
import 'package:parline/core/widgets/bottom_action_bar.dart';
import 'package:parline/core/widgets/pill_segmented.dart';
import 'package:parline/core/widgets/surfaces.dart';
import 'package:parline/features/settings/language_switch.dart';

enum DemoRole { staff, manager }

const demoUsernames = {DemoRole.staff: 'staff.central', DemoRole.manager: 'manager.area1'};

/// S01: sign in, or pick a demo role. Mock mode needs no server.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController(text: demoUsernames[DemoRole.staff]);
  final _password = TextEditingController();
  DemoRole? _role = DemoRole.staff;
  bool _obscure = true;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    if (ref.read(settingsProvider).mockMode) _password.text = demoPassword;
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  void _pickRole(DemoRole role) {
    setState(() {
      _role = role;
      _username.text = demoUsernames[role]!;
      if (ref.read(settingsProvider).mockMode) _password.text = demoPassword;
      _error = null;
    });
  }

  Future<void> _setMock(bool value) async {
    await ref.read(settingsProvider.notifier).setMockMode(value);
    setState(() {
      _error = null;
      if (value) _password.text = demoPassword;
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).signIn(_username.text, _password.text);
    } on AppException catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final mockMode = ref.watch(settingsProvider.select((s) => s.mockMode));
    final expired = ref.watch(sessionProvider.select((s) => s.expired));
    final error = _error;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              const _LoginHeader(),
              Transform.translate(
                offset: const Offset(0, -Space.s10),
                child: AppCard(
                  margin: const EdgeInsets.symmetric(horizontal: Space.s4),
                  padding: const EdgeInsets.fromLTRB(Space.s5, Space.s6, Space.s5, Space.s5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l10n.signInTitle, style: context.text.headlineSmall),
                      DisclosureBanner(
                        message: l10n.demoAccountsDisclosure,
                        margin: const EdgeInsets.only(top: Space.s3),
                      ),
                      if (expired)
                        InlineBanner(
                          tone: Tone.conflict,
                          message: l10n.errorSessionExpired,
                          margin: const EdgeInsets.only(top: Space.s2),
                        ),
                      const SizedBox(height: Space.s5),
                      Text(l10n.demoRole, style: context.text.labelMedium),
                      const SizedBox(height: Space.s2),
                      PillSegmented<DemoRole>(
                        trackColor: AppColors.bgTertiary,
                        segments: [
                          PillSegment(
                            value: DemoRole.staff,
                            label: l10n.roleStaff,
                            icon: Icons.storefront_outlined,
                          ),
                          PillSegment(
                            value: DemoRole.manager,
                            label: l10n.roleManager,
                            icon: Icons.insights_outlined,
                          ),
                        ],
                        selected: _role,
                        onChanged: _pickRole,
                      ),
                      const SizedBox(height: Space.s5),
                      TextFormField(
                        controller: _username,
                        autofillHints: const [AutofillHints.username],
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: l10n.username,
                          prefixIcon: const Icon(Icons.person_outline),
                        ),
                        onChanged: (_) => setState(() => _role = null),
                        validator: (v) => (v ?? '').trim().isEmpty ? l10n.usernameRequired : null,
                      ),
                      const SizedBox(height: Space.s4),
                      TextFormField(
                        controller: _password,
                        obscureText: _obscure,
                        autofillHints: const [AutofillHints.password],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: l10n.password,
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: _obscure ? l10n.showPassword : l10n.hidePassword,
                            icon: Icon(
                              _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            ),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                        validator: (v) => (v ?? '').isEmpty ? l10n.passwordRequired : null,
                      ),
                      const SizedBox(height: Space.s2),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.mockModeLabel, style: context.text.titleSmall),
                        subtitle: Text(l10n.mockModeHelper),
                        value: mockMode,
                        onChanged: _busy ? null : _setMock,
                      ),
                      if (error != null) ...[
                        const SizedBox(height: Space.s2),
                        _LoginError(
                          error: error,
                          onUseMock: mockMode ? null : () => _setMock(true),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        // Sticky in the thumb zone, so it is reachable without scrolling on small phones.
        bottomNavigationBar: BottomActionBar(
          children: [
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? l10n.signingIn : l10n.signIn),
            ),
          ],
        ),
      ),
    );
  }
}

/// Brand-gradient header: app mark, name, one-line promise and the language switch.
class _LoginHeader extends StatelessWidget {
  const _LoginHeader();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final top = MediaQuery.paddingOf(context).top;
    return HeroCard(
      radius: const BorderRadius.vertical(bottom: Radius.circular(Radii.xxl + 8)),
      padding: EdgeInsets.fromLTRB(Space.s5, top + Space.s3, Space.s3, Space.s12 + Space.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.bgPrimary,
                  borderRadius: BorderRadius.circular(Radii.lg),
                ),
                child: const Icon(Icons.inventory_2_rounded, color: AppColors.brandSolid),
              ),
              const Spacer(),
              const LanguageSwitch(onBrand: true),
            ],
          ),
          const SizedBox(height: Space.s5),
          Text(
            l10n.appTitle,
            style: context.text.displaySmall?.copyWith(color: AppColors.textOnBrand),
          ),
          const SizedBox(height: Space.s1),
          Padding(
            padding: const EdgeInsets.only(right: Space.s8),
            child: Text(
              l10n.loginTagline,
              style: context.text.bodyLarge?.copyWith(color: AppColors.textOnBrand),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginError extends StatelessWidget {
  const _LoginError({required this.error, required this.onUseMock});

  final Object error;
  final VoidCallback? onUseMock;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final unreachable = error is NetworkException;
    final message = switch (error) {
      ApiException(code: 'INVALID_CREDENTIALS') => l10n.errorInvalidCredentials,
      NetworkException() => l10n.errorServerUnreachable,
      _ => errorText(l10n, error),
    };
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline, size: 20, color: AppColors.dangerSolid),
              const SizedBox(width: Space.s2),
              Expanded(
                child: Text(
                  message,
                  style: context.text.bodyMedium?.copyWith(color: AppColors.dangerSolid),
                ),
              ),
            ],
          ),
          if (unreachable && onUseMock != null)
            TextButton(onPressed: onUseMock, child: Text(l10n.useMockMode)),
        ],
      ),
    );
  }
}
