import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/settings/theme_cubit.dart';
import '../../../core/theme/brand_colors.dart';
import '../../../core/widgets/brand_mark.dart';
import 'auth_cubit.dart';

/// Sign-in colours, in the style of popular chat apps' sign-in screens
/// (labels above filled fields). Follows the app's theme (Default follows
/// the phone); the toggle at the top right switches it.
class _Auth {
  const _Auth._({
    required this.card,
    required this.field,
    required this.label,
    required this.text,
    required this.muted,
    required this.hint,
    required this.danger,
    required this.focus,
  });

  static const dark = _Auth._(
    card: Color(0xFF1E1A23),
    field: Color(0xFF110E14),
    label: Color(0xFFB9B2C0),
    text: Color(0xFFF2EEF5),
    muted: Color(0xFF9C94A3),
    hint: Color(0xFF6F6776),
    danger: Color(0xFFFF6B6E),
    focus: BrandColors.cyan,
  );

  static const light = _Auth._(
    card: Color(0xFFFFFFFF),
    field: Color(0xFFF2EEF5),
    label: Color(0xFF4B4451),
    text: Color(0xFF1A1520),
    muted: Color(0xFF6F6776),
    hint: Color(0xFF8A8290),
    danger: Color(0xFFC62828),
    focus: BrandColors.purple,
  );

  static _Auth of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  final Color card, field, label, text, muted, hint, danger, focus;

  static const button = Color(0xFF7A3FA6); // white text: 6.6:1
  static const buttonPressed = Color(0xFF66338C);
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.isReauth = false});

  /// Opened from the app after the session ended.
  final bool isReauth;

  static Route<void> reauthRoute() => PageRouteBuilder(
    fullscreenDialog: true,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, _, _) => const LoginPage(isReauth: true),
    transitionsBuilder: (_, a, _, child) =>
        FadeTransition(opacity: a, child: child),
  );

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _obscure = true;
  String? _usernameError;
  String? _passwordError;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() {
      _usernameError = _username.text.trim().isEmpty
          ? 'Enter your username'
          : null;
      _passwordError = _password.text.isEmpty ? 'Enter your password' : null;
    });
    if (_usernameError != null || _passwordError != null) return;
    FocusScope.of(context).unfocus();
    context.read<AuthCubit>().signIn(_username.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final asCard = width >= 600;
    final c = _Auth.of(context);

    final form = _form(context);
    final Widget body = asCard
        ? Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x55000000),
                        blurRadius: 30,
                        offset: Offset(0, 12),
                      ),
                    ],
                  ),
                  child: form,
                ),
              ),
            ),
          )
        : LayoutBuilder(
            // Centred when it fits, scrollable when the keyboard is up.
            builder: (context, c) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight - 56),
                child: Center(child: form),
              ),
            ),
          );

    return BlocListener<AuthCubit, AuthState>(
      listenWhen: (a, b) => b.status == AuthStatus.signedIn && !b.sessionEnded,
      listener: (context, _) {
        if (widget.isReauth) Navigator.of(context).pop();
      },
      child: Theme(
        data: _authTheme(Theme.of(context), c),
        child: Scaffold(
          backgroundColor: asCard ? null : c.card,
          body: DecoratedBox(
            decoration: asCard
                ? const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [BrandColors.purple, Color(0xFF2A1240)],
                    ),
                  )
                : const BoxDecoration(),
            child: SafeArea(
              child: Stack(
                children: [
                  body,
                  const Positioned(top: 4, right: 4, child: _ThemeToggle()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    final c = _Auth.of(context);
    return AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.isReauth)
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                tooltip: 'Back to saved data',
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.arrow_back, color: c.text),
              ),
            )
          else ...[
            Center(child: KlanBrand.logo(height: 76)),
            const SizedBox(height: 20),
          ],
          Text(
            widget.isReauth ? 'Your session has ended' : 'Driver Score Card',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: c.text,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 28),
          // Every error shows here, above the fields: empty fields first,
          // otherwise what the server said.
          BlocSelector<AuthCubit, AuthState, String?>(
            selector: (s) => s.error,
            builder: (context, serverError) {
              final fieldErrors = [?_usernameError, ?_passwordError];
              final message = fieldErrors.isNotEmpty
                  ? fieldErrors.join('\n')
                  : serverError;
              return AnimatedSize(
                duration: const Duration(milliseconds: 180),
                child: message == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: _ErrorBox(message, c),
                      ),
              );
            },
          ),
          _FieldLabel('Username', c, hasError: _usernameError != null),
          const SizedBox(height: 8),
          TextField(
            controller: _username,
            style: TextStyle(color: c.text, fontSize: 16),
            decoration: InputDecoration(
              hintText: 'Enter your username',
              enabledBorder: _usernameError == null ? null : _errorBorder(c),
            ),
            autofillHints: const [AutofillHints.username],
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) {
              if (_usernameError != null) setState(() => _usernameError = null);
            },
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
          const SizedBox(height: 20),
          _FieldLabel('Password', c, hasError: _passwordError != null),
          const SizedBox(height: 8),
          TextField(
            controller: _password,
            focusNode: _passwordFocus,
            obscureText: _obscure,
            style: TextStyle(color: c.text, fontSize: 16),
            obscuringCharacter: '•',
            decoration: InputDecoration(
              hintText: '••••••••',
              enabledBorder: _passwordError == null ? null : _errorBorder(c),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show password' : 'Hide password',
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: c.muted,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            autofillHints: const [AutofillHints.password],
            textInputAction: TextInputAction.done,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) {
              if (_passwordError != null) setState(() => _passwordError = null);
            },
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          BlocSelector<AuthCubit, AuthState, bool>(
            selector: (s) => s.status == AuthStatus.submitting,
            builder: (context, busy) =>
                _SignInButton(busy: busy, onPressed: busy ? null : _submit),
          ),
        ],
      ),
    );
  }

  static OutlineInputBorder _errorBorder(_Auth c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(4),
    borderSide: BorderSide(color: c.danger, width: 1.5),
  );

  static ThemeData _authTheme(ThemeData base, _Auth c) => base.copyWith(
    colorScheme: base.colorScheme.copyWith(
      primary: _Auth.button,
      onSurface: c.text,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.focus,
      selectionColor: c.focus.withValues(alpha: 0.4),
      selectionHandleColor: c.focus,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.field,
      hintStyle: TextStyle(color: c.hint),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: BorderSide(color: c.focus, width: 1.5),
      ),
    ),
  );
}

/// A plain label above a field ("Username"). The error itself shows in the
/// box at the top; the label only turns red to point at the field.
class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, this.c, {this.hasError = false});

  final String text;
  final _Auth c;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: hasError ? c.danger : c.label,
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox(this.message, this.c);

  final String message;
  final _Auth c;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.danger.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: c.danger.withValues(alpha: 0.45)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, color: c.danger, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: c.text, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignInButton extends StatelessWidget {
  const _SignInButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: busy ? 'Signing in' : null,
      child: FilledButton(
        onPressed: onPressed,
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.pressed)
                ? _Auth.buttonPressed
                : _Auth.button,
          ),
          foregroundColor: const WidgetStatePropertyAll(Colors.white),
          textStyle: WidgetStatePropertyAll(
            Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        child: busy ? const _Dots() : const Text('Sign in'),
      ),
    );
  }
}

/// Three dots that pulse in turn while signing in.
class _Dots extends StatefulWidget {
  const _Dots();

  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Opacity(
                opacity: 0.35 + 0.65 * _pulse((_c.value - i * 0.18) % 1),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static double _pulse(double t) => t < 0.5 ? t * 2 : (1 - t) * 2;
}

/// Light/dark switch at the top right of sign-in. Saves the choice, the same
/// as picking Light or Dark in Settings.
class _ThemeToggle extends StatelessWidget {
  const _ThemeToggle();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: dark ? 'Switch to light mode' : 'Switch to dark mode',
      onPressed: () => context.read<ThemeCubit>().set(
        dark ? ThemeMode.light : ThemeMode.dark,
      ),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (child, a) =>
            RotationTransition(turns: a, child: child),
        child: Icon(
          dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          key: ValueKey(dark),
          color: _Auth.of(context).muted,
        ),
      ),
    );
  }
}
