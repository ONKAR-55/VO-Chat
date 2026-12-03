import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/phone_input_field.dart';
import '../../../../core/widgets/vo_button.dart';
import '../../../../core/widgets/vo_scaffold.dart';
import '../../../../core/widgets/vo_text_field.dart';
import '../providers/auth_provider.dart';
import 'otp_verification_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _phoneController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _phoneKey = GlobalKey<PhoneInputFieldState>();

  bool _isSendingOtp = false;
  String? _localError;

  @override
  void dispose() {
    _phoneController.dispose();
    _displayNameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitRegister() async {
    if (!_formKey.currentState!.validate()) return;

    final fullPhone = _phoneKey.currentState?.getFullE164Phone() ?? _phoneController.text.trim();
    if (fullPhone.isEmpty) return;

    setState(() {
      _isSendingOtp = true;
      _localError = null;
    });

    try {
      final authProvider = context.read<AuthProvider>();

      // Prevent duplicate registration and wasted OTP SMS for already-registered numbers
      final alreadyExists = await authProvider.checkPhoneRegistered(fullPhone);
      if (alreadyExists) {
        if (mounted) {
          setState(() {
            _isSendingOtp = false;
            _localError = 'An account with this phone number already exists. Please Sign In.';
          });
        }
        return;
      }

      await authProvider.sendOtp(fullPhone);

      if (mounted) {
        setState(() {
          _isSendingOtp = false;
        });
        context.push(
          RouteNames.otp,
          extra: OtpVerificationScreenArgs(
            phoneNumber: fullPhone,
            password: _passwordController.text,
            displayName: _displayNameController.text.trim().isNotEmpty
                ? _displayNameController.text.trim()
                : null,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString().replaceFirst('ServerException:', '').replaceFirst('AppException:', '').trim();
        setState(() {
          _isSendingOtp = false;
          _localError = msg.isNotEmpty ? msg : 'Failed to send verification SMS';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authProvider = context.watch<AuthProvider>();
    final isLoading = authProvider.status == AuthStatus.authenticating || _isSendingOtp;
    final displayError = _localError ?? authProvider.errorMessage;

    return VoScaffold(
      appBar: AppBar(
        title: const Text('Create Account'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Text(
                'Get Started with VO Chat',
                style: theme.textTheme.displayLarge?.copyWith(fontSize: 26),
              ),
              const SizedBox(height: 8),
              Text(
                'Register with your phone number. Your conversations and keys remain strictly protected on your device.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.lightTextSecondary,
                ),
              ),
              const SizedBox(height: 28),
              if (displayError != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.alertRed.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.alertRed.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: AppColors.alertRed, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          displayError,
                          style: const TextStyle(color: AppColors.alertRed, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
              PhoneInputField(
                key: _phoneKey,
                controller: _phoneController,
              ),
              const SizedBox(height: 16),
              VoTextField(
                label: 'User Name',
                hint: 'e.g. Onkar',
                controller: _displayNameController,
                prefixIcon: const Icon(Icons.person_outline, size: 20),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter your user name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              VoTextField(
                label: 'Password',
                hint: '••••••••',
                controller: _passwordController,
                isPassword: true,
                prefixIcon: const Icon(Icons.lock_outline, size: 20),
                validator: (val) {
                  if (val == null || val.isEmpty) {
                    return 'Please enter a password';
                  }
                  if (val.length < 8) {
                    return 'Password must be at least 8 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 32),
              VoButton(
                label: 'Verify Phone & Register',
                isLoading: isLoading,
                onPressed: _submitRegister,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Already have an account? ',
                    style: theme.textTheme.bodyMedium,
                  ),
                  GestureDetector(
                    onTap: () {
                      context.pop();
                    },
                    child: Text(
                      'Sign In',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
