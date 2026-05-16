import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../utils/constants.dart';
// AdminConfig is defined in constants.dart
import '../home/home_shell.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = true;
  UserRole _selectedRole = UserRole.user;
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscurePassword = true;

  void _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final email = _emailController.text.trim();
    final auth = context.read<AuthService>();
    try {
      if (_selectedRole == UserRole.admin) {
        await auth.signInAsAdmin(email: email, password: _passwordController.text);
        if (mounted) {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeShell()));
        }
      } else if (_isLogin) {
        await auth.signIn(email: email, password: _passwordController.text);
        if (mounted) {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeShell()));
        }
      } else {
        await auth.signUp(
          name: _nameController.text.trim(),
          email: email,
          password: _passwordController.text,
          role: _selectedRole,
        );
        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (_) => AlertDialog(
              title: const Text('Verify Your Email'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.mark_email_read, size: 60, color: AppColors.primary),
                  const SizedBox(height: 16),
                  Text('A verification link has been sent to\n$email', textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  const Text('Please check your inbox and verify your email before logging in.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    setState(() => _isLogin = true);
                  },
                  child: const Text('Go to Login'),
                ),
              ],
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        String msg = e.toString();
        if (msg.contains('email-not-verified')) {
          _showResendVerificationDialog(email);
          return;
        }
        if (msg.contains('not authorized')) msg = 'This email is not authorized as an admin.';
        if (msg.contains('user-not-found')) msg = 'No account found. Please sign up first.';
        if (msg.contains('wrong-password') || msg.contains('invalid-credential')) msg = 'Incorrect email or password.';
        if (msg.contains('email-already-in-use')) msg = 'This email is already registered. Try logging in.';
        if (msg.contains('weak-password')) msg = 'Password is too weak. Use at least 6 characters.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AppColors.error),
        );
      }
    }
  }

  void _showResendVerificationDialog(String email) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Email Not Verified'),
        content: const Text('Please verify your email before logging in. Check your inbox for the verification link.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await context.read<AuthService>().resendVerificationEmail(
                  email: email,
                  password: _passwordController.text,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Verification email resent!'), backgroundColor: AppColors.success),
                  );
                }
              } catch (_) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Failed to resend. Try again later.'), backgroundColor: AppColors.error),
                  );
                }
              }
            },
            child: const Text('Resend Link'),
          ),
        ],
      ),
    );
  }

  void _googleSignIn() async {
    final auth = context.read<AuthService>();
    try {
      await auth.signInWithGoogle(role: _selectedRole);
      if (mounted && auth.currentUser != null) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeShell()));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Google Sign-In failed. Please use email instead.'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),
                Row(
                  children: [
                    const SizedBox(width: 8),
                    Text(
                      _isLogin ? 'Welcome Back' : 'Create an Account',
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primary),
                  ),
                  child: Row(
                    children: [
                      _roleTab('Login as Admin', UserRole.admin),
                      _roleTab('Login as User', UserRole.user),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                if (!_isLogin && _selectedRole == UserRole.user)
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(hintText: 'Enter Full Name', prefixIcon: Icon(Icons.person_outline)),
                    validator: (v) => v == null || v.isEmpty ? 'Name is required' : null,
                  ),
                if (!_isLogin && _selectedRole == UserRole.user) const SizedBox(height: 16),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(hintText: 'Enter Email', prefixIcon: Icon(Icons.email_outlined)),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Email is required';
                    if (!v.contains('@')) return 'Enter a valid email';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    hintText: 'Enter Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Password is required';
                    if (v.length < 6) return 'Password must be at least 6 characters';
                    return null;
                  },
                ),
                const SizedBox(height: 28),
                auth.isLoading
                    ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                    : ElevatedButton(
                        onPressed: _submit,
                        child: Text(_selectedRole == UserRole.admin
                            ? 'Admin Login'
                            : _isLogin
                                ? 'Login'
                                : 'Sign Up'),
                      ),
                if (_selectedRole == UserRole.user) ...[
                  const SizedBox(height: 20),
                  const Row(children: [
                    Expanded(child: Divider()),
                    Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('Or', style: TextStyle(color: AppColors.textSecondary))),
                    Expanded(child: Divider()),
                  ]),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: _googleSignIn,
                    icon: const Text('G', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.error)),
                    label: const Text('Continue with Google'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      side: const BorderSide(color: AppColors.border),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_isLogin)
                    Align(
                      alignment: Alignment.center,
                      child: TextButton(
                        onPressed: () {
                          if (_emailController.text.isNotEmpty) {
                            context.read<AuthService>().resetPassword(_emailController.text.trim());
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Password reset email sent')),
                            );
                          }
                        },
                        child: const Text('Forgot Password? Click here', style: TextStyle(color: AppColors.textSecondary)),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_isLogin ? "Don't have an account? " : 'Already have an account? ',
                          style: const TextStyle(color: AppColors.textSecondary)),
                      GestureDetector(
                        onTap: () => setState(() => _isLogin = !_isLogin),
                        child: Text(_isLogin ? 'Sign Up' : 'Login',
                            style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _roleTab(String label, UserRole role) {
    final selected = _selectedRole == role;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _selectedRole = role;
          if (role == UserRole.admin) _isLogin = true;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.primary,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
}
