import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/user_role.dart';
import '../providers/auth_provider.dart';
import '../providers/role_provider.dart';
import '../widgets/primary_button.dart';

/// Sign-in and registration (Google, guest, email) before entering the app.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  bool _busy = false;
  bool _emailOpen = false;
  bool _register = false;
  UserRole _role = UserRole.patient;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  /// Runs one auth action at a time; routes doctor vs patient after success.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      ref.read(authProvider.notifier).setPendingRole(_role);
      ref.read(sessionRoleProvider.notifier).state = _role;
      await action();
      if (!mounted) return;
      // Always open the side the user picked (clinic vs patient app).
      context.go(_role.isDoctor ? '/doctor' : '/home');
    } catch (error) {
      if (!mounted) return;
      if (_isCanceled(error)) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sign-in Error'),
          content: Text(_messageFor(error)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _isCanceled(Object error) {
    return error is GoogleSignInException &&
        error.code == GoogleSignInExceptionCode.canceled;
  }

  String _messageFor(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'email-already-in-use':
          return 'That email already has an account. Sign in instead.';
        case 'invalid-email':
          return 'Enter a valid email address.';
        case 'weak-password':
          return 'Use a password with at least 6 characters.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Email or password is incorrect.';
        case 'operation-not-allowed':
          return 'Enable Email/Password in Firebase Authentication > Sign-in method.';
        default:
          return error.message ?? error.code;
      }
    }
    if (error is FirebaseException) {
      if (error.code == 'operation-not-allowed' || error.code == 'admin-restricted-operation') {
        return 'Sign-in provider is not enabled in Firebase Console. Please enable "Anonymous" or "Google" provider under Authentication > Sign-in method.';
      }
      return error.message ?? error.code;
    }
    return error.toString();
  }

  void _openPanel({required bool register}) {
    setState(() {
      _emailOpen = true;
      _register = register;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF8EC8F5),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/welcome_hero.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 18, 28, 18),
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  const Text(
                    'Gamified Fit',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      shadows: [
                        Shadow(blurRadius: 16, color: Color(0x66000000)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Move · Recover · Get Stronger',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      shadows: [
                        Shadow(blurRadius: 10, color: Color(0x66000000)),
                      ],
                    ),
                  ),
                  const Spacer(flex: 4),
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 16),
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  if (!_emailOpen) ...[
                    _RolePicker(
                      role: _role,
                      onChanged: (r) => setState(() => _role = r),
                    ),
                    const SizedBox(height: 14),
                    PrimaryButton(
                      label: 'Sign In',
                      onPressed: _busy
                          ? null
                          : () => _openPanel(register: false),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _openPanel(register: true),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF1B2A4A),
                          side: BorderSide.none,
                          minimumSize: const Size.fromHeight(52),
                        ),
                        child: const Text('Create Account'),
                      ),
                    ),
                    if (_role.isPatient)
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _run(
                                  ref.read(authProvider.notifier).signInAsGuest,
                                ),
                        child: const Text(
                          'Continue as Guest',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ] else
                    _AccountPanel(
                      register: _register,
                      busy: _busy,
                      role: _role,
                      name: _name,
                      email: _email,
                      password: _password,
                      onGoogle: () => _run(
                        ref.read(authProvider.notifier).signInWithGoogle,
                      ),
                      onSubmit: () => _run(() {
                        if (_register) {
                          return ref
                              .read(authProvider.notifier)
                              .registerWithEmail(
                                email: _email.text,
                                password: _password.text,
                                displayName: _name.text,
                              );
                        }
                        return ref.read(authProvider.notifier).signInWithEmail(
                              email: _email.text,
                              password: _password.text,
                            );
                      }),
                      onBack: () => setState(() => _emailOpen = false),
                      onToggle: () => setState(() => _register = !_register),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RolePicker extends StatelessWidget {
  const _RolePicker({required this.role, required this.onChanged});

  final UserRole role;
  final ValueChanged<UserRole> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: _RoleChip(
              label: 'Patient',
              selected: role.isPatient,
              onTap: () => onChanged(UserRole.patient),
            ),
          ),
          Expanded(
            child: _RoleChip(
              label: 'Doctor',
              selected: role.isDoctor,
              onTap: () => onChanged(UserRole.doctor),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFF1E4A8C) : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFF1B2A4A),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountPanel extends StatelessWidget {
  const _AccountPanel({
    required this.register,
    required this.busy,
    required this.role,
    required this.name,
    required this.email,
    required this.password,
    required this.onGoogle,
    required this.onSubmit,
    required this.onBack,
    required this.onToggle,
  });

  final bool register;
  final bool busy;
  final UserRole role;
  final TextEditingController name;
  final TextEditingController email;
  final TextEditingController password;
  final VoidCallback onGoogle;
  final VoidCallback onSubmit;
  final VoidCallback onBack;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Text(
            register
                ? (role.isDoctor ? 'Create doctor account' : 'Create patient account')
                : (role.isDoctor ? 'Doctor sign in' : 'Patient sign in'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: 'Continue with Google',
            icon: Icons.g_mobiledata_rounded,
            onPressed: busy ? null : onGoogle,
          ),
          const SizedBox(height: 12),
          if (register)
            TextField(
              controller: name,
              enabled: !busy,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
          if (register) const SizedBox(height: 8),
          TextField(
            controller: email,
            enabled: !busy,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: password,
            enabled: !busy,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: register ? 'Create Account' : 'Sign In',
            onPressed: busy ? null : onSubmit,
          ),
          TextButton(
            onPressed: busy ? null : onToggle,
            child: Text(
              register
                  ? 'Already have an account? Sign in'
                  : 'Need an account? Register',
            ),
          ),
          TextButton(
            onPressed: busy ? null : onBack,
            child: const Text('Back'),
          ),
        ],
      ),
    );
  }
}
