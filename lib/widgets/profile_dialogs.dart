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
  late final TextEditingController _nameController;
  late final TextEditingController _contactController;
  String? _selectedPurokId;
  String? _selectedPurokName;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.fullName);
    _contactController = TextEditingController(
      text: widget.user.contactNumber ?? '',
    );
    _selectedPurokId = widget.user.purokId;
    _selectedPurokName = widget.user.purokName;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final updated = widget.user.copyWith(
        fullName: _nameController.text.trim(),
        contactNumber: _contactController.text.trim().isEmpty
            ? null
            : _contactController.text.trim(),
        purokId: _selectedPurokId,
        purokName: _selectedPurokName,
      );

      await ref.read(authStateProvider.notifier).updateProfile(updated);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated successfully')),
        );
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
    final availablePuroks = widget.user.barangayId != null
        ? LocationData.puroks
              .where((p) => p.barangayId == widget.user.barangayId)
              .toList()
        : <Purok>[];

    return Container(
      padding: EdgeInsets.only(
        bottom:
            MediaQuery.of(context).viewInsets.bottom +
            MediaQuery.of(context).padding.bottom +
            24,
        top: 20,
        left: 24,
        right: 24,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Edit Profile',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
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
              AppTextField(
                label: 'Full Name',
                controller: _nameController,
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Name cannot be empty'
                    : null,
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Contact Number',
                controller: _contactController,
                keyboardType: TextInputType.phone,
                hint: 'e.g. 09171234567',
              ),
              if (availablePuroks.isNotEmpty) ...[
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(
                    labelText: 'Assigned Purok',
                  ),
                  initialValue:
                      availablePuroks.any((p) => p.id == _selectedPurokId)
                      ? _selectedPurokId
                      : null,
                  items: availablePuroks
                      .map(
                        (p) =>
                            DropdownMenuItem(value: p.id, child: Text(p.name)),
                      )
                      .toList(),
                  onChanged: (id) {
                    setState(() {
                      _selectedPurokId = id;
                      _selectedPurokName = availablePuroks
                          .firstWhere((p) => p.id == id)
                          .name;
                    });
                  },
                ),
              ],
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
    if (!_formKey.currentState!.validate()) return;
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password changed successfully')),
        );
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
