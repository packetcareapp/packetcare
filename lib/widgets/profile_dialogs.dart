import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_theme.dart';
import '../data/locations/location_data.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import 'common_widgets.dart';
import 'layout_widgets.dart';

Future<void> showEditProfileSheet(
  BuildContext context,
  WidgetRef ref,
  AppUser user,
) {
  return showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _EditProfileSheetContent(user: user),
  );
}

class _EditProfileSheetContent extends ConsumerStatefulWidget {
  const _EditProfileSheetContent({required this.user});

  final AppUser user;

  @override
  ConsumerState<_EditProfileSheetContent> createState() =>
      _EditProfileSheetContentState();
}

class _EditProfileSheetContentState
    extends ConsumerState<_EditProfileSheetContent> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstNameController;
  late final TextEditingController _middleInitialController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _suffixController;
  late final TextEditingController _contactController;
  String? _selectedPurokId;
  String? _selectedPurokName;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final parsed = NameFieldsGroup.parseFullName(widget.user.fullName);
    _firstNameController = TextEditingController(text: parsed.first);
    _middleInitialController = TextEditingController(text: parsed.middle);
    _lastNameController = TextEditingController(text: parsed.last);
    _suffixController = TextEditingController(text: parsed.suffix);

    _contactController = TextEditingController(
      text: widget.user.contactNumber ?? '',
    );
    _selectedPurokId = widget.user.purokId ?? 'purok-brgy-mun-carmen-puyat-1';
    _selectedPurokName = widget.user.purokName ?? 'Purok 1';
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _middleInitialController.dispose();
    _lastNameController.dispose();
    _suffixController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final missing = validateFormInline(_formKey);
    if (missing != null) {
      setState(() => _error = missing);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final formattedName = NameFieldsGroup.formatFullName(
        first: _firstNameController.text,
        middle: _middleInitialController.text,
        last: _lastNameController.text,
        suffix: _suffixController.text,
      );

      final updated = widget.user.copyWith(
        fullName: formattedName,
        contactNumber: _contactController.text.trim().isEmpty
            ? null
            : _contactController.text.trim(),
        barangayId: LocationData.defaultBarangayId,
        barangayName: 'Barangay Puyat',
        purokId: _selectedPurokId,
        purokName: _selectedPurokName,
      );

      await ref.read(authStateProvider.notifier).updateProfile(updated);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Profile updated')));
      }
    } catch (e) {
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.only(
          bottom:
              MediaQuery.of(context).viewInsets.bottom +
              MediaQuery.of(context).padding.bottom +
              20,
          top: 12,
          left: 24,
          right: 24,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4.5,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Edit Profile',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_error != null) ...[
                  AlertStrip(
                    message: _error!,
                    icon: Icons.error_outline,
                    color: AppColors.error,
                    bgColor: AppColors.errorLight,
                  ),
                  const SizedBox(height: 12),
                ],

                // Catchment area locked indicator
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? theme.colorScheme.surfaceContainerHigh
                        : const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Barangay Puyat, Carmen, Surigao del Sur (Health Center Catchment)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Separated name fields
                NameFieldsGroup(
                  firstNameController: _firstNameController,
                  middleInitialController: _middleInitialController,
                  lastNameController: _lastNameController,
                  suffixController: _suffixController,
                  sectionTitle: 'Full Name',
                ),
                const SizedBox(height: 16),

                // Advance Philippine phone field
                AdvancePhoneField(
                  controller: _contactController,
                  label: 'Contact Number',
                  isRequired: false,
                ),
                const SizedBox(height: 16),

                // 7-Purok Dropdown Field
                PurokDropdownField(
                  selectedPurokId: _selectedPurokId,
                  selectedPurokName: _selectedPurokName,
                  onChanged: (id, name) {
                    setState(() {
                      _selectedPurokId = id;
                      _selectedPurokName = name;
                    });
                  },
                ),
                const SizedBox(height: 24),

                PrimaryButton(
                  label: 'Save Changes',
                  isLoading: _loading,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showChangePasswordDialog(BuildContext context, WidgetRef ref) {
  return showDialog(
    context: context,
    builder: (ctx) => const _ChangePasswordDialogContent(),
  );
}

class _ChangePasswordDialogContent extends ConsumerStatefulWidget {
  const _ChangePasswordDialogContent();

  @override
  ConsumerState<_ChangePasswordDialogContent> createState() =>
      _ChangePasswordDialogContentState();
}

class _ChangePasswordDialogContentState
    extends ConsumerState<_ChangePasswordDialogContent> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final missing = validateFormInline(_formKey);
    if (missing != null) {
      setState(() => _error = missing);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref
          .read(authStateProvider.notifier)
          .changePassword(
            currentPassword: _currentController.text,
            newPassword: _newController.text,
          );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Password changed')));
      }
    } catch (e) {
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Change Password',
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null) ...[
                AlertStrip(
                  message: _error!,
                  icon: Icons.error_outline,
                  color: AppColors.error,
                  bgColor: AppColors.errorLight,
                ),
                const SizedBox(height: 12),
              ],
              AppTextField(
                label: 'Current Password',
                controller: _currentController,
                obscureText: true,
                validator: (v) =>
                    v == null || v.isEmpty ? 'Enter current password' : null,
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'New Password',
                controller: _newController,
                obscureText: true,
                validator: (v) {
                  if (v == null || v.length < 6) {
                    return 'Password must be at least 6 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'Confirm New Password',
                controller: _confirmController,
                obscureText: true,
                validator: (v) {
                  if (v != _newController.text) {
                    return 'Passwords do not match';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _loading ? null : _submit,
          child: _loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Update Password'),
        ),
      ],
    );
  }
}
