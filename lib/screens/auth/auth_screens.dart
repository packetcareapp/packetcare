import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config/app_theme.dart';
import '../../config/constants.dart';
import '../../data/locations/location_data.dart';
import '../../models/models.dart';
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
  String? _error;
  String? _selectedDemoRole;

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
      await ref
          .read(authStateProvider.notifier)
          .login(_emailController.text.trim(), _passwordController.text);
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
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Please enter your email or username'
                  : null,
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
            const SizedBox(height: 10),

            // Forgot Password Link
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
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
            ),
            const SizedBox(height: 20),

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

  final _nameController = TextEditingController();
  final _contactController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  UserRole _role = UserRole.parent;
  String? _municipalityId = LocationData.defaultMunicipalityId;
  String? _barangayId = LocationData.defaultBarangayId;
  String? _purokId;

  @override
  void initState() {
    super.initState();
    _purokId = LocationData.puroksForBarangay(LocationData.defaultBarangayId)
        .firstOrNull
        ?.id;
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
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
        if (_nameController.text.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please enter your full name')),
          );
          return false;
        }
        if (_contactController.text.trim().length < 10) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Please enter a valid Philippine mobile number (e.g. 09171234567)',
              ),
            ),
          );
          return false;
        }
        return true;
      case 2:
        if (_emailController.text.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please enter email or username')),
          );
          return false;
        }
        if (_passwordController.text.length < 6) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Password must be at least 6 characters long'),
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
        if (_municipalityId == null ||
            _barangayId == null ||
            _purokId == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Please select your municipality, barangay, and purok',
              ),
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
    try {
      await ref.read(authStateProvider.notifier).register(
            fullName: _nameController.text.trim(),
            contactNumber: _contactController.text.trim(),
            emailOrUsername: _emailController.text.trim(),
            password: _passwordController.text,
            role: _role,
            barangayId: _barangayId!,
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
    final municipalities = ref.watch(municipalitiesProvider);
    final barangays = ref.watch(barangaysProvider(_municipalityId));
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
                  _stepLocationAndReview(municipalities, barangays),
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
  // STEP 1: PERSONAL DETAILS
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
            'Your contact details will be used for official immunization notifications.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 24),
          AppTextField(
            label: 'Full Name',
            controller: _nameController,
            hint: 'e.g. Maria Santos Dela Cruz',
            prefixIcon: Icons.person_outline_rounded,
            validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
          ),
          const SizedBox(height: 20),
          AppTextField(
            label: 'Philippine Mobile Number',
            controller: _contactController,
            hint: '09XXXXXXXXX',
            keyboardType: TextInputType.phone,
            prefixIcon: Icons.phone_android_rounded,
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              'Automated SMS appointment reminders will be dispatched to this number',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // STEP 2: ACCOUNT CREDENTIALS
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
            'Create a secure login for your mobile health session.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 24),
          AppTextField(
            label: 'Email or Username',
            controller: _emailController,
            hint: 'e.g. maria.santos@email.com',
            prefixIcon: Icons.alternate_email_rounded,
          ),
          const SizedBox(height: 20),
          AppTextField(
            label: 'Password',
            controller: _passwordController,
            hint: 'Minimum 6 characters',
            obscureText: true,
            prefixIcon: Icons.lock_outline_rounded,
          ),
          const SizedBox(height: 20),
          AppTextField(
            label: 'Confirm Password',
            controller: _confirmController,
            hint: 'Re-enter your password',
            obscureText: true,
            prefixIcon: Icons.lock_outline_rounded,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // STEP 3: CATCHMENT AREA & REVIEW
  // ---------------------------------------------------------------------------
  Widget _stepLocationAndReview(
    AsyncValue<List<Municipality>> municipalities,
    AsyncValue<List<Barangay>> barangays,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final mun = LocationData.municipalityById(_municipalityId ?? '');
    final brgy = LocationData.barangayById(_barangayId ?? '');
    final purok = LocationData.purokById(_purokId ?? '');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text(
            'Catchment Health Station & Review',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Connect your account to your local Barangay Health Station jurisdiction.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 20),

          // Municipality Dropdown
          municipalities.when(
            data: (list) => DropdownButtonFormField<String>(
              decoration: InputDecoration(
                labelText: 'Municipality / RHU',
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
              ),
              initialValue: _municipalityId,
              items: list
                  .map(
                    (m) => DropdownMenuItem(
                      value: m.id,
                      child: Text('${m.name}, ${m.province}'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() {
                _municipalityId = v;
                _barangayId = v == LocationData.defaultMunicipalityId
                    ? LocationData.defaultBarangayId
                    : null;
                _purokId = _barangayId != null
                    ? LocationData.puroksForBarangay(_barangayId!).firstOrNull?.id
                    : null;
              }),
            ),
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => const Text('Failed to load municipalities'),
          ),
          const SizedBox(height: 16),

          // Barangay Dropdown
          barangays.when(
            data: (list) => DropdownButtonFormField<String>(
              decoration: InputDecoration(
                labelText: 'Barangay Health Station',
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
              ),
              initialValue: _barangayId,
              items: list
                  .map(
                    (b) => DropdownMenuItem(value: b.id, child: Text(b.name)),
                  )
                  .toList(),
              onChanged: (v) => setState(() {
                _barangayId = v;
                _purokId = v != null
                    ? LocationData.puroksForBarangay(v).firstOrNull?.id
                    : null;
              }),
            ),
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => const Text('Failed to load barangays'),
          ),
          const SizedBox(height: 16),

          // Purok Manual Input & Management
          PurokManualInputSelector(
            barangayId: _barangayId,
            selectedPurokId: _purokId,
            onChanged: (id, name) {
              setState(() => _purokId = id);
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
                  label: 'Full Name',
                  value: _nameController.text.isNotEmpty
                      ? _nameController.text
                      : 'Not entered',
                  icon: Icons.person_outline_rounded,
                ),
                const Divider(height: 16),
                _ReviewRow(
                  label: 'Mobile SMS',
                  value: _contactController.text.isNotEmpty
                      ? _contactController.text
                      : 'Not entered',
                  icon: Icons.phone_android_rounded,
                ),
                const Divider(height: 16),
                _ReviewRow(
                  label: 'Jurisdiction',
                  value: [
                    brgy?.name,
                    purok?.name,
                    mun?.name,
                  ].where((s) => s != null && s.isNotEmpty).join(' · '),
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
