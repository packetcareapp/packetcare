import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_config.dart';
import '../../config/app_theme.dart';
import '../../config/constants.dart';
import '../../data/locations/location_data.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/auth_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/layout_widgets.dart';

// =============================================================================
// LOGIN SCREEN
// =============================================================================

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _hasAttemptedSubmit = false;
  bool _showProfileRecovery = false;
  bool _isRecoveringProfile = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRememberedCredentials();
  }

  Future<void> _loadRememberedCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedEmail = prefs.getString('paketcare_remember_email');
      final remember = prefs.getBool('paketcare_remember_me') ?? false;
      if (remember && savedEmail != null && savedEmail.isNotEmpty && mounted) {
        setState(() {
          _rememberMe = true;
          _emailController.text = savedEmail;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    setState(() => _hasAttemptedSubmit = true);
    if (!validateFormWithWarning(context, _formKey)) return;
    setState(() {
      _isLoading = true;
      _error = null;
      _showProfileRecovery = false;
    });
    try {
      final emailOrUser = _emailController.text.trim();
      final password = _passwordController.text;

      await ref.read(authStateProvider.notifier).login(emailOrUser, password);

      // Persist or remove remembered email
      try {
        final prefs = await SharedPreferences.getInstance();
        if (_rememberMe) {
          await prefs.setString('paketcare_remember_email', emailOrUser);
          await prefs.setBool('paketcare_remember_me', true);
        } else {
          await prefs.remove('paketcare_remember_email');
          await prefs.setBool('paketcare_remember_me', false);
        }
      } catch (_) {}

      if (mounted) {
        final user = ref.read(authStateProvider).value;
        if (user != null) _redirectByRole(user.role);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _showProfileRecovery = e is MissingAccountProfileException;
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _recoverMissingProfile() async {
    final details = await showDialog<_MissingProfileDetails>(
      context: context,
      builder: (context) =>
          _MissingProfileRecoveryDialog(isWebPlatform: kIsWeb),
    );
    if (details == null || !mounted) return;

    setState(() => _isRecoveringProfile = true);
    try {
      final user = await ref
          .read(authStateProvider.notifier)
          .recoverMissingProfile(
            fullName: details.fullName,
            contactNumber: details.contactNumber,
            role: details.role,
            barangayId: LocationData.defaultBarangayId,
            purokId: details.purokId,
          );
      if (!mounted) return;
      if (user.status != AccountStatus.active) {
        setState(() {
          _error = null;
          _showProfileRecovery = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Profile restored. Your staff account is pending administrator approval.',
            ),
          ),
        );
        return;
      }
      _redirectByRole(user.role);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString().replaceFirst('Exception: ', '');
          _showProfileRecovery = true;
        });
      }
    } finally {
      if (mounted) setState(() => _isRecoveringProfile = false);
    }
  }

  void _redirectByRole(UserRole role) {
    switch (role) {
      case UserRole.bhw:
        context.go('/bhw');
      case UserRole.nurse:
        context.go('/nurse');
      case UserRole.admin:
        context.go('/admin/verify'); // one-time code first
      case UserRole.parent:
        context.go('/parent');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authState = ref.watch(authStateProvider);
    final startupError = authState.whenOrNull(
      error: (error, _) => error.toString().replaceFirst('Exception: ', ''),
    );
    final errorMessage = _error ?? startupError;
    final needsProfileRecovery =
        _showProfileRecovery ||
        authState.error is MissingAccountProfileException;

    return AuthLayout(
      title: 'Welcome Back',
      subtitle: 'Sign in to manage vaccine records.',
      compactAtShortHeight: true,
      child: Form(
        key: _formKey,
        autovalidateMode: _hasAttemptedSubmit
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Error banner
            if (errorMessage != null) ...[
              AlertStrip(
                message: errorMessage,
                icon: Icons.error_outline_rounded,
                color: AppColors.error,
                bgColor: AppColors.errorLight,
              ),
              const SizedBox(height: 20),
            ],
            if (needsProfileRecovery) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const ValueKey('recover_missing_profile'),
                  onPressed: _isRecoveringProfile
                      ? null
                      : _recoverMissingProfile,
                  icon: _isRecoveringProfile
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.person_add_alt_1_rounded),
                  label: Text(
                    _isRecoveringProfile
                        ? 'Saving profile...'
                        : 'Complete profile',
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],

            // Email / Username Input
            AppTextField(
              label: 'Email or Username',
              isRequired: true,
              controller: _emailController,
              hint: 'Email or username',
              prefixIcon: Icons.alternate_email_rounded,
              keyboardType: TextInputType.emailAddress,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Enter your email or username';
                }
                final text = v.trim();
                if (text.contains('@') &&
                    !AdvanceEmailField.realEmailRegex.hasMatch(text)) {
                  return 'Enter a valid email address';
                }
                if (!text.contains('@') && text.length < 3) {
                  return 'Username must be at least 3 characters';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),

            // Password Input
            AppTextField(
              label: 'Password',
              isRequired: true,
              controller: _passwordController,
              hint: 'Password',
              obscureText: _obscurePassword,
              prefixIcon: Icons.lock_outline_rounded,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              suffix: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) {
                  return 'Enter your password';
                }
                if (v.length < 6) {
                  return 'Password must be at least 6 characters';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),

            // Remember Me Toggle & Forgot Password Row
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 24,
                      width: 24,
                      child: Checkbox(
                        value: _rememberMe,
                        activeColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                        onChanged: (val) =>
                            setState(() => _rememberMe = val ?? false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => setState(() => _rememberMe = !_rememberMe),
                      child: Text(
                        'Remember Me',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () => context.push('/forgot-password'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 32),
                  ),
                  child: const Text(
                    'Forgot Password?',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Sign In Button
            PrimaryButton(
              label: 'Sign In',
              onPressed: _login,
              isLoading: _isLoading,
            ),
            const SizedBox(height: 16),

            // Create Account CTA
            Center(
              child: OutlinedButton(
                onPressed: () => context.push('/register'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                ),
                child: const Text(
                  'Create an Account',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Privacy & Compliance Notice
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.security_rounded,
                    size: 14,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'DOH Data Privacy & Clinical Security Compliant',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MissingProfileDetails {
  const _MissingProfileDetails({
    required this.fullName,
    required this.contactNumber,
    required this.role,
    required this.purokId,
  });

  final String fullName;
  final String contactNumber;
  final UserRole role;
  final String purokId;
}

class _MissingProfileRecoveryDialog extends StatefulWidget {
  const _MissingProfileRecoveryDialog({required this.isWebPlatform});

  final bool isWebPlatform;

  @override
  State<_MissingProfileRecoveryDialog> createState() =>
      _MissingProfileRecoveryDialogState();
}

class _MissingProfileRecoveryDialogState
    extends State<_MissingProfileRecoveryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _contactNumberController = TextEditingController();
  late final List<UserRole> _roles;
  late UserRole _role;
  late final List<Purok> _puroks;
  late String _purokId;

  @override
  void initState() {
    super.initState();
    _roles = UserRole.values
        .where(
          (role) =>
              role != UserRole.admin &&
              isRoleAllowedForPlatform(
                role,
                isWebPlatform: widget.isWebPlatform,
              ),
        )
        .toList();
    _role = _roles.first;
    _puroks = LocationData.puroksForBarangay(LocationData.defaultBarangayId);
    _purokId = _puroks.first.id;
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _contactNumberController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      _MissingProfileDetails(
        fullName: _fullNameController.text.trim(),
        contactNumber: _contactNumberController.text.trim(),
        role: _role,
        purokId: _purokId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final barangayName = LocationData.defaultBarangay.name;
    return AlertDialog(
      title: const Text('Complete your account profile'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your sign-in is verified, but your PacketCare profile is '
                  'missing. Add the details below to restore access.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                TextFormField(
                  key: const ValueKey('profile_recovery_full_name'),
                  controller: _fullNameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Full name',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter your full name'
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const ValueKey('profile_recovery_contact_number'),
                  controller: _contactNumberController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Mobile number',
                    hintText: '09XXXXXXXXX',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      value != null &&
                          AppConstants.phoneRegex.hasMatch(value.trim())
                      ? null
                      : 'Enter a valid mobile number',
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<UserRole>(
                  key: const ValueKey('profile_recovery_role'),
                  initialValue: _role,
                  decoration: const InputDecoration(
                    labelText: 'Account type',
                    border: OutlineInputBorder(),
                  ),
                  items: _roles
                      .map(
                        (role) => DropdownMenuItem(
                          value: role,
                          child: Text(role.label),
                        ),
                      )
                      .toList(),
                  onChanged: (role) {
                    if (role != null) setState(() => _role = role);
                  },
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  key: const ValueKey('profile_recovery_purok'),
                  initialValue: _purokId,
                  decoration: const InputDecoration(
                    labelText: 'Purok',
                    border: OutlineInputBorder(),
                  ),
                  items: _puroks
                      .map(
                        (purok) => DropdownMenuItem(
                          value: purok.id,
                          child: Text(purok.name),
                        ),
                      )
                      .toList(),
                  onChanged: (purokId) {
                    if (purokId != null) {
                      setState(() => _purokId = purokId);
                    }
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  'Barangay: $barangayName, ${LocationData.defaultMunicipality.name}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (_role != UserRole.parent) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Staff profiles remain pending until an administrator '
                    'approves them.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save profile')),
      ],
    );
  }
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.isWebPlatform});

  final bool? isWebPlatform;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  static const _stepLabels = [
    'Select Role',
    'Personal Details',
    'Account Credentials',
    'Catchment & Review',
  ];

  final _pageController = PageController();
  int _step = 0;
  bool _isLoading = false;

  final _firstNameController = TextEditingController();
  final _middleInitialController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _suffixController = TextEditingController();
  final _contactController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  late UserRole _role;
  final String _barangayId = LocationData.defaultBarangayId;
  String? _purokId = 'purok-brgy-mun-carmen-puyat-1';
  String? _purokName = 'Purok 1';

  bool get _isWebPlatform => widget.isWebPlatform ?? kIsWeb;

  @override
  void initState() {
    super.initState();
    _role = _isWebPlatform ? UserRole.bhw : UserRole.parent;
    final firstPurok = LocationData.puroksForBarangay(
      LocationData.defaultBarangayId,
    ).firstOrNull;
    if (firstPurok != null) {
      _purokId = firstPurok.id;
      _purokName = firstPurok.name;
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _firstNameController.dispose();
    _middleInitialController.dispose();
    _lastNameController.dispose();
    _suffixController.dispose();
    _contactController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  /// Checks every field on the current step and lists all problems at once.
  bool _validateStep() {
    final problems = <String>[];
    switch (_step) {
      case 1:
        if (_firstNameController.text.trim().isEmpty) {
          problems.add('First name');
        }
        if (_lastNameController.text.trim().isEmpty) {
          problems.add('Last name');
        }
        final contact = _contactController.text.trim();
        if (!AppConstants.phoneRegex.hasMatch(contact)) {
          problems.add('Mobile number (11 digits, starts with 09)');
        }
      case 2:
        final email = _emailController.text.trim();
        if (email.isEmpty) {
          problems.add('Email address');
        } else if (!AdvanceEmailField.realEmailRegex.hasMatch(email)) {
          problems.add('Valid email address (e.g. maria@email.com)');
        }
        if (_passwordController.text.length < 8) {
          problems.add('Password (at least 8 characters)');
        }
        if (_confirmController.text.isEmpty) {
          problems.add('Confirm password');
        } else if (_passwordController.text != _confirmController.text) {
          problems.add('Passwords must match');
        }
      case 3:
        if (_purokId == null || _purokId!.isEmpty) problems.add('Purok');
      default:
        break;
    }
    if (problems.isEmpty) return true;
    showFormWarning(context, problems);
    return false;
  }

  void _next() {
    if (!_validateStep()) return;
    if (_step < 3) {
      setState(() => _step++);
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      _register();
    }
  }

  void _back() {
    if (_step > 0) {
      setState(() => _step--);
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      context.pop();
    }
  }

  Future<void> _register() async {
    setState(() => _isLoading = true);
    final fullName = NameFieldsGroup.formatFullName(
      first: _firstNameController.text,
      middle: _middleInitialController.text,
      last: _lastNameController.text,
      suffix: _suffixController.text,
    );

    try {
      final created = await ref
          .read(authStateProvider.notifier)
          .register(
            fullName: fullName,
            contactNumber: _contactController.text.trim(),
            emailOrUsername: _emailController.text.trim(),
            password: _passwordController.text,
            role: _role,
            barangayId: _barangayId,
            purokId: _purokId!,
          );
      if (!mounted) return;
      if (created.status != AccountStatus.active) {
        final roleName = _role == UserRole.nurse
            ? 'Nurse'
            : 'Barangay Health Worker (BHW)';
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Registration submitted'),
            content: Text(
              'Your $roleName account is awaiting approval by the RHU '
              'administrator. You can sign in once it is approved.',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        if (mounted) context.go('/login');
        return;
      }
      context.go(_role == UserRole.bhw ? '/bhw' : '/parent');
    } catch (e) {
      if (mounted) {
        if (e is EmailConfirmationRequiredException) {
          final isStaff = _role != UserRole.parent;
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Confirm your email'),
              content: Text(
                isStaff
                    ? 'Check your email for a confirmation link. After '
                          'confirming, your staff account will still need '
                          'approval by the RHU administrator.'
                    : 'Check your email for a confirmation link before '
                          'signing in.',
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Continue to login'),
                ),
              ],
            ),
          );
          if (mounted) context.go('/login');
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: isDark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Column(
          children: [
            // Top Branded Header with Step Progress
            Container(
              width: double.infinity,
              color: Theme.of(context).scaffoldBackgroundColor,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.pageHorizontal,
                    12,
                    AppSpacing.pageHorizontal,
                    20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            onPressed: _back,
                            icon: const Icon(Icons.arrow_back_ios_new_rounded),
                          ),
                          const Expanded(
                            child: Text(
                              'Create Account',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: StepProgressHeader(
                          currentStep: _step,
                          totalSteps: 4,
                          labels: _stepLabels,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Step Content Pages
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _stepRole(),
                  _stepPersonal(),
                  _stepAccount(),
                  _stepLocationAndReview(),
                ],
              ),
            ),

            // Bottom Navigation Buttons
            Container(
              padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    if (_step > 0)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _back,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadius.lg),
                            ),
                          ),
                          child: const Text('Back'),
                        ),
                      ),
                    if (_step > 0) const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: PrimaryButton(
                        label: _step == 3 ? 'Create Account' : 'Continue',
                        onPressed: _isLoading ? null : _next,
                        isLoading: _isLoading && _step == 3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // STEP 0: ROLE SELECTION
  // ---------------------------------------------------------------------------
  Widget _stepRole() {
    final roles = _isWebPlatform
        ? const [UserRole.bhw, UserRole.nurse]
        : const [UserRole.parent];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text(
            'Select your registration role',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Choose how you will participate in the community immunization network:',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),

          for (var index = 0; index < roles.length; index++) ...[
            _registrationRoleOption(roles[index]),
            if (index + 1 < roles.length) const SizedBox(height: 14),
          ],
          const SizedBox(height: 20),

          AlertStrip(
            message: _isWebPlatform
                ? 'Self-registered BHW and nurse accounts need RHU administrator '
                      'approval before sign-in. Admin accounts can only be '
                      'created by an existing, verified administrator.'
                : 'Parent and caregiver accounts are created in the mobile app. '
                      'Staff accounts must register through the Flutter web system.',
            icon: Icons.shield_outlined,
            color: AppColors.info,
            bgColor: AppColors.infoLight,
          ),
        ],
      ),
    );
  }

  Widget _registrationRoleOption(UserRole role) {
    final (title, subtitle, icon, color) = switch (role) {
      UserRole.parent => (
        'Parent / Caregiver',
        'Access your child\'s digital health booklet, view upcoming DOH '
            'immunization milestones, and receive automated SMS reminders.',
        Icons.family_restroom_rounded,
        AppColors.parentAccent,
      ),
      UserRole.bhw => (
        'Barangay Health Worker (BHW)',
        'Register infants in your assigned Purok, record routine vaccines at '
            'doorstep visits, triage defaulters, and sync offline.',
        Icons.medical_services_rounded,
        AppColors.primary,
      ),
      UserRole.nurse => (
        'Nurse',
        'Record vaccine doses and maintain child immunization histories for '
            'your health station.',
        Icons.local_hospital_rounded,
        AppColors.primary,
      ),
      UserRole.admin => throw ArgumentError.value(
        role,
        'role',
        'Admin accounts are created by an existing administrator.',
      ),
    };

    return _RoleOptionCard(
      role: title,
      subtitle: subtitle,
      icon: icon,
      color: color,
      isSelected: _role == role,
      onTap: () => setState(() => _role = role),
    );
  }

  // ---------------------------------------------------------------------------
  // STEP 1: PERSONAL DETAILS (SEPARATED NAME & ADVANCE PHONE)
  // ---------------------------------------------------------------------------
  Widget _stepPersonal() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text(
            'Tell us about yourself',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Names are recorded according to official civil registry records. Mobile number is used for automated SMS vaccine schedule alerts.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),

          // Separated Name Fields Group
          NameFieldsGroup(
            firstNameController: _firstNameController,
            middleInitialController: _middleInitialController,
            lastNameController: _lastNameController,
            suffixController: _suffixController,
            sectionTitle: 'Civil Registry Name',
          ),
          const SizedBox(height: 20),

          // Advance Phone Field
          AdvancePhoneField(
            controller: _contactController,
            helperText:
                'Automated DOH SMS appointment reminders and alerts will be sent to this 11-digit mobile number.',
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // STEP 2: ACCOUNT CREDENTIALS (REAL EMAIL & ADVANCE PASSWORD)
  // ---------------------------------------------------------------------------
  Widget _stepAccount() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text(
            'Set up your security credentials',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Create a secure login for your mobile health session with verified email and strict security standards.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),

          // Advance Email Field
          AdvanceEmailField(
            controller: _emailController,
            label: 'Official Email Address',
            hint: 'e.g. maria.santos@email.com',
          ),
          const SizedBox(height: 20),

          // Advance Password Field with Live Rules Checklist
          AdvancePasswordField(
            controller: _passwordController,
            label: 'Password',
            hint: 'Minimum 8 characters with mixed case & numbers',
          ),
          const SizedBox(height: 20),

          // Confirm Password Field
          AppTextField(
            label: 'Confirm Password',
            controller: _confirmController,
            hint: 'Re-enter your password to confirm',
            obscureText: true,
            prefixIcon: Icons.lock_outline_rounded,
            validator: (v) {
              if (v == null || v.isEmpty) return 'Please confirm password';
              if (v != _passwordController.text) {
                return 'Passwords do not match';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // STEP 3: CATCHMENT AREA (BARANGAY PUYAT & 7 PUROKS) & REVIEW
  // ---------------------------------------------------------------------------
  Widget _stepLocationAndReview() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final formattedName = NameFieldsGroup.formatFullName(
      first: _firstNameController.text,
      middle: _middleInitialController.text,
      last: _lastNameController.text,
      suffix: _suffixController.text,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text(
            'Catchment Jurisdiction & Review',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'This application is exclusively designated for Barangay Puyat, Municipality of Carmen, Surigao del Sur. Please select your official Purok.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),

          // Fixed Barangay Puyat Health Station Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.35),
                width: 1.2,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.local_hospital_rounded,
                    color: AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: const Text(
                              'OFFICIAL CATCHMENT',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Barangay Puyat Health Station',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Municipality of Carmen · Province of Surigao del Sur',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 7 Official Puroks Dropdown Field (Without add/deduct)
          PurokDropdownField(
            selectedPurokId: _purokId,
            selectedPurokName: _purokName,
            onChanged: (id, name) {
              setState(() {
                _purokId = id;
                _purokName = name;
              });
            },
          ),

          const SizedBox(height: 24),
          const Divider(height: 1),
          const SizedBox(height: 16),

          // Review Summary Card
          Text(
            'Registration Summary',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark
                  ? theme.colorScheme.surfaceContainerHigh
                  : Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: Column(
              children: [
                _ReviewRow(
                  label: 'Selected Role',
                  value: _role == UserRole.parent
                      ? 'Parent / Caregiver'
                      : 'Barangay Health Worker',
                  icon: _role == UserRole.parent
                      ? Icons.family_restroom_rounded
                      : Icons.medical_services_rounded,
                ),
                const Divider(height: 16),
                _ReviewRow(
                  label: 'Registered Name',
                  value: formattedName.isNotEmpty
                      ? formattedName
                      : 'Not entered',
                  icon: Icons.person_outline_rounded,
                ),
                const Divider(height: 16),
                _ReviewRow(
                  label: 'Verified Email',
                  value: _emailController.text.isNotEmpty
                      ? _emailController.text.trim()
                      : 'Not entered',
                  icon: Icons.alternate_email_rounded,
                ),
                const Divider(height: 16),
                _ReviewRow(
                  label: 'Mobile SMS Alerts',
                  value: _contactController.text.isNotEmpty
                      ? _contactController.text
                      : 'Not entered',
                  icon: Icons.phone_android_rounded,
                ),
                const Divider(height: 16),
                _ReviewRow(
                  label: 'Catchment Jurisdiction',
                  value: 'Barangay Puyat · ${_purokName ?? "Purok 1"} · Carmen',
                  icon: Icons.location_on_rounded,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleOptionCard extends StatelessWidget {
  const _RoleOptionCard({
    required this.role,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  final String role;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('role-select-$role'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isSelected
                ? color.withValues(alpha: isDark ? 0.2 : 0.1)
                : (isDark
                      ? theme.colorScheme.surfaceContainerHigh
                      : Colors.white),
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(
              color: isSelected ? color : theme.colorScheme.outlineVariant,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(icon, size: 24, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            role,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? color
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        Icon(
                          isSelected
                              ? Icons.check_circle_rounded
                              : Icons.circle_outlined,
                          size: 20,
                          color: isSelected
                              ? color
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value.isNotEmpty ? value : '-',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// FORGOT PASSWORD SCREEN
// =============================================================================

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();
  bool _sent = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authServiceProvider)
          .resetPassword(_controller.text.trim());
      if (mounted) setState(() => _sent = true);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error
              .toString()
              .replaceFirst('Exception: ', '')
              .replaceFirst('Bad state: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openWebRecovery() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final webRecoveryUrl = Uri.parse(
        AppConfig.passwordRecoveryRedirectUrl,
      ).replace(path: '/forgot-password', query: null, fragment: null);
      final opened = await launchUrl(
        webRecoveryUrl,
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        throw Exception('Unable to open the browser. Please try again.');
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error
              .toString()
              .replaceFirst('Exception: ', '')
              .replaceFirst('Bad state: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWebPlatform = ref.read(authServiceProvider).isWebPlatform;
    return AuthLayout(
      title: 'Reset Password',
      subtitle: isWebPlatform
          ? 'Enter the email address linked to your PacketCare account.'
          : 'Continue in your browser to request a secure reset link.',
      child: isWebPlatform
          ? Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_error != null) ...[
                    AlertStrip(
                      message: _error!,
                      icon: Icons.error_outline_rounded,
                      color: AppColors.error,
                      bgColor: AppColors.errorLight,
                    ),
                    const SizedBox(height: 20),
                  ],
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.shield_rounded,
                          color: AppColors.primary,
                          size: 24,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'If an account exists for this email, we will send a secure password reset link.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  AppTextField(
                    label: 'Email address',
                    isRequired: true,
                    controller: _controller,
                    hint: 'name@example.com',
                    prefixIcon: Icons.mail_outline_rounded,
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      if (email.isEmpty) return 'Enter your email address';
                      if (!AdvanceEmailField.realEmailRegex.hasMatch(email)) {
                        return 'Enter a valid email address';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),
                  if (_sent) ...[
                    AlertStrip(
                      message:
                          'If the address is registered, a reset link is on its way. Check your email inbox.',
                      icon: Icons.check_circle_rounded,
                      color: AppColors.success,
                      bgColor: AppColors.successLight,
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: TextButton.icon(
                        onPressed: () => context.go('/login'),
                        icon: const Icon(Icons.arrow_back_rounded, size: 16),
                        label: const Text('Return to Sign In'),
                      ),
                    ),
                  ] else ...[
                    PrimaryButton(
                      label: 'Send Recovery Link',
                      onPressed: _send,
                      isLoading: _loading,
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: () => context.pop(),
                        child: const Text('Back to Sign In'),
                      ),
                    ),
                  ],
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_error != null) ...[
                  AlertStrip(
                    message: _error!,
                    icon: Icons.error_outline_rounded,
                    color: AppColors.error,
                    bgColor: AppColors.errorLight,
                  ),
                  const SizedBox(height: 20),
                ],
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        color: AppColors.primary,
                        size: 24,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'For security, request and open your reset email in the same browser. Continue to PacketCare web to start.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Continue in Browser',
                  onPressed: _openWebRecovery,
                  isLoading: _loading,
                ),
                const SizedBox(height: 16),
                Center(
                  child: TextButton(
                    onPressed: () => context.pop(),
                    child: const Text('Back to Sign In'),
                  ),
                ),
              ],
            ),
    );
  }
}

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmationController = TextEditingController();
  bool _loading = false;
  bool _updated = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authServiceProvider)
          .updatePassword(newPassword: _passwordController.text);
      await ref.read(authStateProvider.notifier).logout();
      if (mounted) setState(() => _updated = true);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error
              .toString()
              .replaceFirst('Exception: ', '')
              .replaceFirst('Bad state: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Set a new password',
      subtitle: 'Choose a new password for your PacketCare account.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_error != null) ...[
              AlertStrip(
                message: _error!,
                icon: Icons.error_outline_rounded,
                color: AppColors.error,
                bgColor: AppColors.errorLight,
              ),
              const SizedBox(height: 20),
            ],
            if (_updated) ...[
              const AlertStrip(
                message: 'Password updated. You can now sign in.',
                icon: Icons.check_circle_rounded,
                color: AppColors.success,
                bgColor: AppColors.successLight,
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                label: 'Return to Sign In',
                onPressed: () => context.go('/login'),
              ),
            ] else ...[
              AppTextField(
                label: 'New password',
                controller: _passwordController,
                obscureText: true,
                isRequired: true,
                validator: (value) {
                  if ((value ?? '').length < 8) {
                    return 'Password must be at least 8 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),
              AppTextField(
                label: 'Confirm new password',
                controller: _confirmationController,
                obscureText: true,
                isRequired: true,
                validator: (value) {
                  if ((value ?? '').isEmpty) {
                    return 'Confirm your new password';
                  }
                  if (value != _passwordController.text) {
                    return 'Passwords do not match';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: 'Save New Password',
                onPressed: _save,
                isLoading: _loading,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
