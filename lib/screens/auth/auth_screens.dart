import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/app_theme.dart';
import '../../config/constants.dart';
import '../../data/locations/location_data.dart';
import '../../providers/providers.dart';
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
  String? _error;
  String? _selectedDemoRole;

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
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final emailOrUser = _emailController.text.trim();
      final password = _passwordController.text;

      await ref
          .read(authStateProvider.notifier)
          .login(emailOrUser, password);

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
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _fillDemo(String role, String email) {
    setState(() {
      _selectedDemoRole = role;
      _emailController.text = email;
      _passwordController.text = 'password123';
      _error = null;
    });
  }

  void _redirectByRole(UserRole role) {
    switch (role) {
      case UserRole.bhw:
        context.go('/bhw');
      case UserRole.admin:
        context.go('/admin');
      case UserRole.parent:
        context.go('/parent');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AuthLayout(
      title: 'Welcome Back',
      subtitle:
          'Sign in to access maternal and infant immunization records, catchment surveillance, and clinical schedules.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Error banner
            if (_error != null) ...[
              AlertStrip(
                message: _error!,
                icon: Icons.error_outline_rounded,
                color: AppColors.error,
                bgColor: AppColors.errorLight,
              ),
              const SizedBox(height: 20),
            ],

            // 1-Tap Quick Demo Role Selector
            Row(
              children: [
                Container(
                  width: 4,
                  height: 16,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '1-Tap Demo Role Switcher',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Select any role to test clinical features and role permissions:',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),

            // Demo Role Cards Row
            Row(
              children: [
                Expanded(
                  child: _DemoRoleCard(
                    roleName: 'Parent',
                    persona: 'Maria Santos',
                    icon: Icons.family_restroom_rounded,
                    color: const Color(0xFF8B5CF6),
                    isSelected: _selectedDemoRole == 'Parent',
                    onTap: () => _fillDemo('Parent', 'maria@email.com'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DemoRoleCard(
                    roleName: 'BHW',
                    persona: 'Ana Reyes',
                    icon: Icons.medical_services_rounded,
                    color: AppColors.primary,
                    isSelected: _selectedDemoRole == 'BHW',
                    onTap: () => _fillDemo('BHW', 'ana.bhw@email.com'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DemoRoleCard(
                    roleName: 'Admin',
                    persona: 'Carmen RHU',
                    icon: Icons.shield_rounded,
                    color: AppColors.success,
                    isSelected: _selectedDemoRole == 'Admin',
                    onTap: () => _fillDemo('Admin', 'admin@paketcare.gov'),
                  ),
                ),
              ],
            ),
            if (_selectedDemoRole != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 14,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Auto-filled: $_selectedDemoRole Credentials (password123)',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),
            const Divider(height: 1),
            const SizedBox(height: 20),

            // Email / Username Input
            AppTextField(
              label: 'Email or Username',
              controller: _emailController,
              hint: 'Enter your registered email or username',
              prefixIcon: Icons.alternate_email_rounded,
              keyboardType: TextInputType.emailAddress,
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Please enter your email or username';
                }
                final text = v.trim();
                if (text.contains('@') &&
                    !AdvanceEmailField.realEmailRegex.hasMatch(text)) {
                  return 'Please enter a valid real email address (e.g. maria@email.com)';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),

            // Password Input
            AppTextField(
              label: 'Password',
              controller: _passwordController,
              hint: 'Enter your account password',
              obscureText: _obscurePassword,
              prefixIcon: Icons.lock_outline_rounded,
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
              validator: (v) => v == null || v.isEmpty
                  ? 'Please enter your password'
                  : null,
            ),
            const SizedBox(height: 12),

            // Remember Me Toggle & Forgot Password Row
            Row(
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
                const Spacer(),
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
                  'Create an Account (Parent or BHW)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Privacy & Compliance Notice
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.security_rounded,
                    size: 14,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'DOH Data Privacy & Clinical Security Compliant',
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.onSurfaceVariant,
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

class _DemoRoleCard extends StatelessWidget {
  const _DemoRoleCard({
    required this.roleName,
    required this.persona,
    required this.icon,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  final String roleName;
  final String persona;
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
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? color.withValues(alpha: isDark ? 0.22 : 0.12)
                : (isDark
                    ? theme.colorScheme.surfaceContainerHigh
                    : Colors.white),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: isSelected ? color : theme.colorScheme.outlineVariant,
              width: isSelected ? 2 : 1,
            ),
            boxShadow: [
              if (isSelected && !isDark)
                BoxShadow(
                  color: color.withValues(alpha: 0.15),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 14, color: color),
                  ),
                  const Spacer(),
                  if (isSelected)
                    Icon(Icons.check_circle_rounded, size: 14, color: color),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                roleName,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? color : theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                persona,
                style: TextStyle(
                  fontSize: 10.5,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// REGISTER SCREEN (MULTI-STEP WIZARD)
// =============================================================================

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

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

  UserRole _role = UserRole.parent;
  final String _barangayId = LocationData.defaultBarangayId;
  String? _purokId = 'purok-brgy-mun-carmen-puyat-1';
  String? _purokName = 'Purok 1';

  @override
  void initState() {
    super.initState();
    final firstPurok =
        LocationData.puroksForBarangay(LocationData.defaultBarangayId)
            .firstOrNull;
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

  bool _validateStep() {
    switch (_step) {
      case 0:
        // Role is always selected
        return true;
      case 1:
        if (_firstNameController.text.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please enter your first name')),
          );
          return false;
        }
        if (_lastNameController.text.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please enter your last name')),
          );
          return false;
        }
        final contact = _contactController.text.trim();
        if (contact.length != 11 || !contact.startsWith('09')) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Please enter a valid 11-digit Philippine mobile number (e.g. 09171234567)',
              ),
            ),
          );
          return false;
        }
        return true;
      case 2:
        final email = _emailController.text.trim();
        if (email.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please enter an email address')),
          );
          return false;
        }
        if (!AdvanceEmailField.realEmailRegex.hasMatch(email)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Please enter a valid real email address (e.g. maria@email.com)',
              ),
            ),
          );
          return false;
        }
        if (_passwordController.text.length < 8) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Password must be at least 8 characters long'),
            ),
          );
          return false;
        }
        if (_passwordController.text != _confirmController.text) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Passwords do not match')),
          );
          return false;
        }
        return true;
      case 3:
        if (_purokId == null || _purokId!.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please select your Purok in Barangay Puyat'),
            ),
          );
          return false;
        }
        return true;
      default:
        return true;
    }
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
      await ref.read(authStateProvider.notifier).register(
            fullName: fullName,
            contactNumber: _contactController.text.trim(),
            emailOrUsername: _emailController.text.trim(),
            password: _passwordController.text,
            role: _role,
            barangayId: _barangayId,
            purokId: _purokId!,
          );
      if (mounted) context.go(_role == UserRole.bhw ? '/bhw' : '/parent');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
          ),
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
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Column(
          children: [
            // Top Branded Header with Step Progress
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(gradient: AppColors.heroGradient),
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
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                            ),
                          ),
                          const Expanded(
                            child: Text(
                              'Create Account',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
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
                          onDark: true,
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
                        label: _step == 3 ? 'Complete Registration' : 'Continue',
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
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text(
            'Select your registration role',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Choose how you will participate in the community immunization network:',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 20),

          // Parent Role Option
          _RoleOptionCard(
            role: 'Parent / Caregiver',
            subtitle:
                'Access your child\'s digital health booklet, view upcoming DOH immunization milestones, and receive automated SMS reminders.',
            icon: Icons.family_restroom_rounded,
            color: const Color(0xFF8B5CF6),
            isSelected: _role == UserRole.parent,
            onTap: () => setState(() => _role = UserRole.parent),
          ),
          const SizedBox(height: 14),

          // BHW Role Option
          _RoleOptionCard(
            role: 'Barangay Health Worker (BHW)',
            subtitle:
                'Register infants in your assigned Purok, record routine vaccines at doorstep visits, triage defaulters, and sync offline.',
            icon: Icons.medical_services_rounded,
            color: AppColors.primary,
            isSelected: _role == UserRole.bhw,
            onTap: () => setState(() => _role = UserRole.bhw),
          ),
          const SizedBox(height: 20),

          AlertStrip(
            message:
                'Administrative accounts are provisioned exclusively by the Carmen Rural Health Unit for Barangay Puyat.',
            icon: Icons.shield_outlined,
            color: AppColors.info,
            bgColor: AppColors.infoLight,
          ),
        ],
      ),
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
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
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
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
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
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'This application is exclusively designated for Barangay Puyat, Municipality of Carmen, Cebu. Please select your official Purok.',
            style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 18),

          // Fixed Barangay Puyat Health Station Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                    : [const Color(0xFFEFF6FF), const Color(0xFFDBEAFE)],
              ),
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
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: const Text(
                              'OFFICIAL CATCHMENT',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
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
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Municipality of Carmen · Province of Cebu',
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
              fontWeight: FontWeight.w800,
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
                  value: formattedName.isNotEmpty ? formattedName : 'Not entered',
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
            boxShadow: [
              if (isSelected && !isDark)
                BoxShadow(
                  color: color.withValues(alpha: 0.15),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
            ],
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
                              fontWeight: FontWeight.w800,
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
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const Spacer(),
        Text(
          value.isNotEmpty ? value : '-',
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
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
  final _controller = TextEditingController();
  bool _sent = false;
  bool _loading = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_controller.text.trim().isEmpty) return;
    setState(() => _loading = true);
    await ref.read(authServiceProvider).resetPassword(_controller.text.trim());
    setState(() {
      _loading = false;
      _sent = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Reset Password',
      subtitle:
          'Enter your registered email or Philippine mobile number to receive a secure recovery code.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                    'We will dispatch a secure 6-digit recovery code via SMS and email.',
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
            label: 'Email or Mobile Number',
            controller: _controller,
            hint: 'e.g. maria@email.com or 09171234567',
            prefixIcon: Icons.mail_outline_rounded,
          ),
          const SizedBox(height: 24),
          if (_sent) ...[
            AlertStrip(
              message:
                  'Recovery instructions dispatched. Please check your SMS messages or email inbox.',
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
              label: 'Send Recovery Code',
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
    );
  }
}
