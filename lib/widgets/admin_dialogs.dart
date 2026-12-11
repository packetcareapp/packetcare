import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../config/app_theme.dart';
import '../config/constants.dart';
import '../data/locations/location_data.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import 'common_widgets.dart';
import 'layout_widgets.dart';

/// An existing, verified administrator creates staff accounts.
void showAddStaffAccountDialog(
  BuildContext context,
  WidgetRef ref, {
  UserRole role = UserRole.bhw,
}) {
  final noun = switch (role) {
    UserRole.bhw => 'BHW',
    UserRole.nurse => 'Nurse',
    UserRole.admin => 'Admin',
    UserRole.parent => throw ArgumentError.value(
      role,
      'role',
      'Administrators can only create staff accounts.',
    ),
  };
  final firstNameController = TextEditingController();
  final middleInitialController = TextEditingController();
  final lastNameController = TextEditingController();
  final suffixController = TextEditingController();
  final contactController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  const selectedBarangayId = LocationData.defaultBarangayId;
  String? selectedPurokId = PuyatPuroks.list.first.id;
  final formKey = GlobalKey<FormState>();
  bool loading = false;
  String? error;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setDialogState) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Register New $noun',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (error != null) ...[
                    AlertStrip(
                      message: error!,
                      icon: Icons.error_outline,
                      color: AppColors.error,
                      bgColor: AppColors.errorLight,
                    ),
                    const SizedBox(height: 12),
                  ],
                  NameFieldsGroup(
                    sectionTitle: '$noun Full Name',
                    firstNameController: firstNameController,
                    middleInitialController: middleInitialController,
                    lastNameController: lastNameController,
                    suffixController: suffixController,
                  ),
                  const SizedBox(height: 12),
                  AdvancePhoneField(
                    controller: contactController,
                    label: 'Contact Number',
                    isRequired: true,
                  ),
                  const SizedBox(height: 12),
                  AdvanceEmailField(
                    controller: emailController,
                    label: 'Email Address',
                    isRequired: true,
                  ),
                  const SizedBox(height: 12),
                  AdvancePasswordField(
                    controller: passwordController,
                    label: 'Initial Password',
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.location_city_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Barangay',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                ),
                              ),
                              Text(
                                'Puyat, Carmen',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.lock_outline, size: 16, color: Colors.grey),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  PurokDropdownField(
                    selectedPurokId: selectedPurokId,
                    labelText: 'Assigned Purok (7 Puroks)',
                    onChanged: (id, name) {
                      setDialogState(() => selectedPurokId = id);
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: loading ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: loading
                  ? null
                  : () async {
                      final missing = validateFormInline(formKey);
                      if (missing != null) {
                        setDialogState(() => error = missing);
                        return;
                      }
                      setDialogState(() {
                        loading = true;
                        error = null;
                      });
                      try {
                        final fullName = NameFieldsGroup.formatFullName(
                          first: firstNameController.text,
                          middle: middleInitialController.text,
                          last: lastNameController.text,
                          suffix: suffixController.text,
                        );
                        await ref
                            .read(authServiceProvider)
                            .register(
                              fullName: fullName,
                              contactNumber: contactController.text.trim(),
                              emailOrUsername: emailController.text.trim(),
                              password: passwordController.text,
                              role: role,
                              barangayId: selectedBarangayId,
                              purokId: selectedPurokId ?? '',
                              createdByAdmin: true,
                            );
                        ref.invalidate(usersProvider);
                        if (context.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '$noun account registered successfully',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() {
                          error = e.toString().replaceFirst('Exception: ', '');
                          loading = false;
                        });
                      }
                    },
              child: loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text('Register $noun'),
            ),
          ],
        );
      },
    ),
  );
}

void showEditUserDialog(BuildContext context, WidgetRef ref, AppUser u) {
  final nameParts = NameFieldsGroup.parseFullName(u.fullName);
  final firstNameController = TextEditingController(text: nameParts.first);
  final middleInitialController = TextEditingController(text: nameParts.middle);
  final lastNameController = TextEditingController(text: nameParts.last);
  final suffixController = TextEditingController(text: nameParts.suffix);
  final contactController = TextEditingController(text: u.contactNumber ?? '');
  final emailController = TextEditingController(
    text: u.email ?? u.username ?? '',
  );
  String? selectedPurokId = u.purokId;
  AccountStatus selectedStatus = u.status;
  final formKey = GlobalKey<FormState>();
  bool loading = false;
  String? error;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setDialogState) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Edit ${u.role.label} Account',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (error != null) ...[
                    AlertStrip(
                      message: error!,
                      icon: Icons.error_outline,
                      color: AppColors.error,
                      bgColor: AppColors.errorLight,
                    ),
                    const SizedBox(height: 12),
                  ],
                  NameFieldsGroup(
                    sectionTitle: 'Full Name',
                    firstNameController: firstNameController,
                    middleInitialController: middleInitialController,
                    lastNameController: lastNameController,
                    suffixController: suffixController,
                  ),
                  const SizedBox(height: 12),
                  AdvancePhoneField(
                    controller: contactController,
                    label: 'Contact Number',
                    isRequired: true,
                  ),
                  const SizedBox(height: 12),
                  AdvanceEmailField(
                    controller: emailController,
                    label: 'Email / Username',
                    isRequired: true,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<AccountStatus>(
                    decoration: const InputDecoration(
                      labelText: 'Account Status',
                    ),
                    initialValue: selectedStatus,
                    items: AccountStatus.values
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(s.name.toUpperCase()),
                          ),
                        )
                        .toList(),
                    onChanged: (s) {
                      if (s != null) {
                        setDialogState(() => selectedStatus = s);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.location_city_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Barangay',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                ),
                              ),
                              Text(
                                'Puyat, Carmen',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.lock_outline, size: 16, color: Colors.grey),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  PurokDropdownField(
                    selectedPurokId: selectedPurokId,
                    labelText: 'Assigned Purok',
                    onChanged: (id, name) {
                      setDialogState(() => selectedPurokId = id);
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: loading ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: loading
                  ? null
                  : () async {
                      final missing = validateFormInline(formKey);
                      if (missing != null) {
                        setDialogState(() => error = missing);
                        return;
                      }
                      setDialogState(() {
                        loading = true;
                        error = null;
                      });
                      try {
                        final emailVal = emailController.text.trim();
                        final isEmail = emailVal.contains('@');
                        final formattedName = NameFieldsGroup.formatFullName(
                          first: firstNameController.text,
                          middle: middleInitialController.text,
                          last: lastNameController.text,
                          suffix: suffixController.text,
                        );
                        final purokObj = PuyatPuroks.list
                            .where((p) => p.id == selectedPurokId)
                            .firstOrNull;

                        final updated = u.copyWith(
                          fullName: formattedName,
                          contactNumber: contactController.text.trim(),
                          email: isEmail ? emailVal : u.email,
                          username: !isEmail ? emailVal : u.username,
                          status: selectedStatus,
                          barangayId: LocationData.defaultBarangayId,
                          barangayName: 'Barangay Puyat',
                          purokId: selectedPurokId,
                          purokName: purokObj?.name ?? u.purokName,
                        );

                        await ref
                            .read(dataRepositoryProvider)
                            .updateUser(updated);
                        ref.invalidate(usersProvider);

                        if (context.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'User "${updated.fullName}" updated',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() {
                          error = e.toString().replaceFirst('Exception: ', '');
                          loading = false;
                        });
                      }
                    },
              child: loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save Changes'),
            ),
          ],
        );
      },
    ),
  );
}

void showDeleteUserConfirmation(
  BuildContext context,
  WidgetRef ref,
  AppUser u,
) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: AppColors.error),
          SizedBox(width: 8),
          Text(
            'Delete User',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
          ),
        ],
      ),
      content: Text(
        'Are you sure you want to permanently delete "${u.fullName}" (${u.role.label})?\n\nThis will remove the user account and revoke system access.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () async {
            Navigator.pop(ctx);
            await ref.read(dataRepositoryProvider).deleteUser(u.id);
            ref.invalidate(usersProvider);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('User "${u.fullName}" deleted')),
              );
            }
          },
          child: const Text('Delete'),
        ),
      ],
    ),
  );
}

void showUserDetailsDialog(BuildContext context, WidgetRef ref, AppUser u) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          CircleAvatar(
            backgroundColor: Theme.of(ctx).colorScheme.primaryContainer,
            child: Text(
              u.fullName.isNotEmpty ? u.fullName[0].toUpperCase() : 'U',
              style: TextStyle(
                color: Theme.of(ctx).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  u.fullName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  u.role.label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListRow(
              title: 'Contact',
              subtitle: u.contactNumber ?? '-',
              showDivider: true,
            ),
            ListRow(
              title: 'Email / Username',
              subtitle: u.email ?? u.username ?? '-',
              showDivider: true,
            ),
            ListRow(
              title: 'Barangay',
              subtitle: u.barangayName ?? '-',
              showDivider: true,
            ),
            ListRow(
              title: 'Purok',
              subtitle: u.purokName ?? '-',
              showDivider: true,
            ),
            ListRow(
              title: 'Account Status',
              subtitle: u.status.name.toUpperCase(),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: u.status == AccountStatus.active
                      ? (Theme.of(ctx).brightness == Brightness.dark
                            ? AppColors.success.withValues(alpha: 0.16)
                            : AppColors.successLight)
                      : (Theme.of(ctx).brightness == Brightness.dark
                            ? AppColors.error.withValues(alpha: 0.16)
                            : AppColors.errorLight),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  u.status.name.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: u.status == AccountStatus.active
                        ? AppColors.success
                        : AppColors.error,
                  ),
                ),
              ),
              showDivider: true,
            ),
          ],
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.delete_outline, color: AppColors.error),
          tooltip: 'Delete User',
          onPressed: () {
            Navigator.pop(ctx);
            showDeleteUserConfirmation(context, ref, u);
          },
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('Edit'),
          onPressed: () {
            Navigator.pop(ctx);
            showEditUserDialog(context, ref, u);
          },
        ),
        FilledButton.tonal(
          onPressed: () async {
            final newStatus = u.status == AccountStatus.active
                ? AccountStatus.disabled
                : AccountStatus.active;
            Navigator.pop(ctx);
            try {
              await ref
                  .read(dataRepositoryProvider)
                  .updateUser(u.copyWith(status: newStatus));
              ref.invalidate(usersProvider);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      u.status == AccountStatus.pending
                          ? '${u.fullName} approved'
                          : 'Account status changed to ${newStatus.name}',
                    ),
                  ),
                );
              }
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(e.toString().replaceFirst('Exception: ', '')),
                    backgroundColor: AppColors.error,
                  ),
                );
              }
            }
          },
          child: Text(switch (u.status) {
            AccountStatus.active => 'Deactivate',
            AccountStatus.pending => 'Approve',
            AccountStatus.disabled => 'Activate',
          }),
        ),
      ],
    ),
  );
}

void showAddBarangayDialog(BuildContext context, WidgetRef ref) {
  final nameController = TextEditingController();
  final coverageTargetController = TextEditingController(text: '85');
  final formKey = GlobalKey<FormState>();

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Add Barangay',
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
      ),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              label: 'Barangay Name',
              controller: nameController,
              hint: 'e.g. Barangay Poblacion III',
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Target Coverage (%)',
              controller: coverageTargetController,
              keyboardType: TextInputType.number,
              validator: (v) => v == null || int.tryParse(v) == null
                  ? 'Enter valid percentage'
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Only Barangay Puyat is supported.'),
              ),
            );
          },
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

void showBarangayDetailSheet(BuildContext context, Barangay b) {
  showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSheetState) {
        final puroks = LocationData.puroksForBarangay(b.id);
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;

        return SafeArea(
          top: false,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              24,
              12,
              24,
              20 +
                  MediaQuery.of(context).viewInsets.bottom +
                  MediaQuery.of(context).padding.bottom,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4.5,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            b.municipality,
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _AdminMiniStatCard(
                          label: 'Coverage',
                          value:
                              '${(b.coveragePercent ?? 0).toStringAsFixed(0)}%',
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: _AdminMiniStatCard(
                          label: 'Target',
                          value: '85%',
                          color: AppColors.warning,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _AdminMiniStatCard(
                          label: 'Children',
                          value: '${b.childCount ?? 0}',
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Text(
                        'Puroks in this Barangay',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          '${puroks.length} active',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (puroks.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'No puroks listed for this barangay. Add one below.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  else
                    ...puroks.map(
                      (p) => Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? theme.colorScheme.surface
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              size: 16,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Text(
                                    'Station: ${b.assignedBhw ?? "Unassigned BHW"}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                              child: const Text(
                                'Official Purok',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.15),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.verified_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Official fixed catchment: 7 Puroks of Barangay Puyat, Municipality of Carmen, Surigao del Sur.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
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
      },
    ),
  );
}

void showEditChildSheet(BuildContext context, WidgetRef ref, Child child) {
  final childNameParts = NameFieldsGroup.parseFullName(child.fullName);
  final childFirst = TextEditingController(text: childNameParts.first);
  final childMiddle = TextEditingController(text: childNameParts.middle);
  final childLast = TextEditingController(text: childNameParts.last);
  final childSuffix = TextEditingController(text: childNameParts.suffix);

  final guardNameParts = NameFieldsGroup.parseFullName(
    child.guardianName ?? '',
  );
  final guardFirst = TextEditingController(text: guardNameParts.first);
  final guardMiddle = TextEditingController(text: guardNameParts.middle);
  final guardLast = TextEditingController(text: guardNameParts.last);
  final guardSuffix = TextEditingController(text: guardNameParts.suffix);

  final contactController = TextEditingController(
    text: child.contactNumber ?? '',
  );
  final birthplaceController = TextEditingController(
    text: child.birthplace ?? '',
  );
  final addressController = TextEditingController(text: child.address ?? '');
  final motherController = TextEditingController(text: child.motherName ?? '');
  final fatherController = TextEditingController(text: child.fatherName ?? '');
  final heightController = TextEditingController(
    text: child.birthHeightCm?.toString() ?? '',
  );
  final weightController = TextEditingController(
    text: child.birthWeightKg?.toString() ?? '',
  );
  final healthCenterController = TextEditingController(
    text: child.healthCenter ?? '',
  );
  final familyNoController = TextEditingController(
    text: child.familyNumber ?? '',
  );
  String? linkedParentId = child.parentId;
  DateTime dob = child.dateOfBirth;
  String sex = child.sex;
  String? selectedPurokId = child.purokId ?? PuyatPuroks.list.first.id;
  final formKey = GlobalKey<FormState>();
  bool loading = false;
  String? error;

  showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSheetState) {
        final theme = Theme.of(context);
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                bottom:
                    MediaQuery.of(context).viewInsets.bottom +
                    MediaQuery.of(context).padding.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4.5,
                      margin: const EdgeInsets.only(top: 12, bottom: 4),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Edit Child Details',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Flexible(
                    child: Form(
                      key: formKey,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (error != null) ...[
                              AlertStrip(
                                message: error!,
                                icon: Icons.error_outline,
                                color: AppColors.error,
                                bgColor: AppColors.errorLight,
                              ),
                              const SizedBox(height: 12),
                            ],
                            NameFieldsGroup(
                              sectionTitle: "Child's Full Name",
                              firstNameController: childFirst,
                              middleInitialController: childMiddle,
                              lastNameController: childLast,
                              suffixController: childSuffix,
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: AppTextField(
                                    label: 'Date of Birth',
                                    readOnly: true,
                                    controller: TextEditingController(
                                      text: DateFormat.yMMMd().format(dob),
                                    ),
                                    onTap: () async {
                                      final picked = await showDatePicker(
                                        context: context,
                                        initialDate: dob,
                                        firstDate: DateTime(2018),
                                        lastDate: DateTime.now(),
                                      );
                                      if (picked != null) {
                                        setSheetState(() => dob = picked);
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    decoration: const InputDecoration(
                                      labelText: 'Sex',
                                    ),
                                    initialValue: sex,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'Male',
                                        child: Text('Male'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'Female',
                                        child: Text('Female'),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setSheetState(() => sex = v);
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            NameFieldsGroup(
                              sectionTitle: "Guardian's Full Name",
                              firstNameController: guardFirst,
                              middleInitialController: guardMiddle,
                              lastNameController: guardLast,
                              suffixController: guardSuffix,
                            ),
                            const SizedBox(height: 14),
                            AdvancePhoneField(
                              controller: contactController,
                              label: 'Guardian Contact Number',
                              isRequired: false,
                            ),
                            const SizedBox(height: 14),
                            AppTextField(
                              label: 'Birthplace',
                              isRequired: true,
                              controller: birthplaceController,
                              hint:
                                  'e.g. Carmen RHU / Danao Provincial Hospital',
                            ),
                            const SizedBox(height: 14),
                            AppTextField(
                              label: 'Address',
                              isRequired: true,
                              controller: addressController,
                            ),
                            const SizedBox(height: 14),
                            AppTextField(
                              label: "Mother's name",
                              controller: motherController,
                            ),
                            const SizedBox(height: 14),
                            AppTextField(
                              label: "Father's name",
                              controller: fatherController,
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: AppTextField(
                                    label: 'Birth height (cm)',
                                    controller: heightController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: AppTextField(
                                    label: 'Birth weight (kg)',
                                    controller: weightController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            AppTextField(
                              label: 'Health center',
                              isRequired: true,
                              controller: healthCenterController,
                            ),
                            const SizedBox(height: 14),
                            AppTextField(
                              label: 'Family no.',
                              controller: familyNoController,
                            ),
                            const SizedBox(height: 14),
                            Consumer(
                              builder: (context, ref, _) {
                                final parents =
                                    ref
                                        .watch(usersProvider(UserRole.parent))
                                        .valueOrNull ??
                                    const <AppUser>[];
                                return DropdownButtonFormField<String?>(
                                  initialValue: linkedParentId,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Linked parent account (view access)',
                                  ),
                                  items: [
                                    const DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text('Not linked'),
                                    ),
                                    for (final p in parents)
                                      DropdownMenuItem<String?>(
                                        value: p.id,
                                        child: Text(
                                          p.fullName,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (v) =>
                                      setSheetState(() => linkedParentId = v),
                                );
                              },
                            ),
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight.withValues(
                                  alpha: 0.35,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.25,
                                  ),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.location_city_rounded,
                                    color: AppColors.primary,
                                    size: 20,
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Jurisdiction',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey,
                                          ),
                                        ),
                                        Text(
                                          'Barangay Puyat, Carmen, Surigao del Sur',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.lock_outline,
                                    size: 16,
                                    color: Colors.grey,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            PurokDropdownField(
                              selectedPurokId: selectedPurokId,
                              labelText: 'Purok (7 Puroks)',
                              onChanged: (id, name) {
                                setSheetState(() => selectedPurokId = id);
                              },
                            ),
                            const SizedBox(height: 24),
                            PrimaryButton(
                              label: 'Save Changes',
                              isLoading: loading,
                              onPressed: () async {
                                final missing = validateFormInline(formKey);
                                if (missing != null) {
                                  setSheetState(() => error = missing);
                                  return;
                                }
                                setSheetState(() {
                                  loading = true;
                                  error = null;
                                });
                                try {
                                  final formattedChild =
                                      NameFieldsGroup.formatFullName(
                                        first: childFirst.text,
                                        middle: childMiddle.text,
                                        last: childLast.text,
                                        suffix: childSuffix.text,
                                      );
                                  final formattedGuard =
                                      NameFieldsGroup.formatFullName(
                                        first: guardFirst.text,
                                        middle: guardMiddle.text,
                                        last: guardLast.text,
                                        suffix: guardSuffix.text,
                                      );
                                  final purokObj = PuyatPuroks.list
                                      .where((p) => p.id == selectedPurokId)
                                      .firstOrNull;

                                  String? clean(TextEditingController c) =>
                                      c.text.trim().isEmpty
                                      ? null
                                      : c.text.trim();
                                  final updatedChild = Child(
                                    id: child.id,
                                    parentId: linkedParentId,
                                    registeredBy: child.registeredBy,
                                    overallStatus: child.overallStatus,
                                    createdAt: child.createdAt,
                                    address: clean(addressController),
                                    motherName: clean(motherController),
                                    fatherName: clean(fatherController),
                                    birthHeightCm: double.tryParse(
                                      heightController.text.trim(),
                                    ),
                                    birthWeightKg: double.tryParse(
                                      weightController.text.trim(),
                                    ),
                                    healthCenter: clean(healthCenterController),
                                    familyNumber: clean(familyNoController),
                                    fullName: formattedChild,
                                    dateOfBirth: dob,
                                    sex: sex,
                                    guardianName: formattedGuard,
                                    contactNumber: contactController.text
                                        .trim(),
                                    birthplace: birthplaceController.text
                                        .trim(),
                                    barangayId: LocationData.defaultBarangayId,
                                    barangayName: 'Barangay Puyat',
                                    purokId: selectedPurokId,
                                    purokName:
                                        purokObj?.name ?? child.purokName,
                                    birthHistory: '',
                                  );

                                  await ref
                                      .read(dataRepositoryProvider)
                                      .updateChild(
                                        updatedChild,
                                        actor: ref
                                            .read(authStateProvider)
                                            .value!,
                                      );
                                  ref.invalidate(childrenProvider);
                                  ref.invalidate(
                                    childProvider(updatedChild.id),
                                  );

                                  if (context.mounted) {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Child "${updatedChild.fullName}" updated',
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setSheetState(() {
                                    error = e.toString().replaceFirst(
                                      'Exception: ',
                                      '',
                                    );
                                    loading = false;
                                  });
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

void showChildRecordsSheet(BuildContext context, WidgetRef ref, Child child) {
  final theme = Theme.of(context);
  showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        padding: EdgeInsets.fromLTRB(
          24,
          12,
          24,
          16 + MediaQuery.of(context).padding.bottom,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4.5,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        child.fullName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${child.barangayName ?? ""} Â· ${child.ageLabel}',
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      ),
                    ],
                  ),
                ),
                StatusChip(status: child.overallStatus),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Immunization History',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<ImmunizationSchedule>>(
                future: ref.read(dataRepositoryProvider).getSchedules(child.id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const LoadingView();
                  }
                  final schedules = snapshot.data ?? [];
                  if (schedules.isEmpty) {
                    return const EmptyState(message: 'No schedules recorded.');
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: schedules.length,
                    itemBuilder: (_, i) {
                      final s = schedules[i];
                      return ListRow(
                        title: s.vaccineName ?? '',
                        subtitle:
                            'Scheduled: ${DateFormat.yMMMd().format(s.scheduledDate)}'
                            '${s.dateGiven != null ? "\nGiven: ${DateFormat.yMMMd().format(s.dateGiven!)}" : ""}',
                        trailing: StatusChip(status: s.status),
                        showDivider: true,
                      );
                    },
                  );
                },
              ),
            ),
            PrimaryButton(
              label: 'Open Full Child Details',
              onPressed: () {
                Navigator.pop(ctx);
                context.push('/bhw/child/${child.id}');
              },
            ),
          ],
        ),
      ),
    ),
  );
}

void showNotificationSettingsDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Notification Settings',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Automated Reminders',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const ListRow(
              title: '3 Days Before Schedule',
              subtitle: 'Send SMS & Push notification',
              trailing: Icon(Icons.check_circle, color: AppColors.success),
              showDivider: true,
            ),
            const ListRow(
              title: '1 Day Before Schedule',
              subtitle: 'Send final reminder SMS',
              trailing: Icon(Icons.check_circle, color: AppColors.success),
              showDivider: true,
            ),
            const ListRow(
              title: 'Day-of Due Alert',
              subtitle: 'Alert Parent and assigned BHW',
              trailing: Icon(Icons.check_circle, color: AppColors.success),
              showDivider: true,
            ),
            const ListRow(
              title: 'Overdue Follow-up',
              subtitle: 'Flag in Defaulter list after 7 days',
              trailing: Icon(Icons.check_circle, color: AppColors.warning),
              showDivider: true,
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Save Settings'),
        ),
      ],
    ),
  );
}

void showSmsSettingsDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'SMS Gateway Configuration',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ListRow(
              title: 'SMS Gateway Provider',
              subtitle: 'Semaphore Philippines (api.semaphore.co)',
              showDivider: true,
            ),
            const ListRow(
              title: 'Sender ID',
              subtitle: 'PACKET CARE',
              showDivider: true,
            ),
            const ListRow(
              title: 'Gateway Status',
              subtitle: 'Connected (Ready for Dispatch)',
              trailing: Icon(Icons.check_circle, color: AppColors.success),
              showDivider: true,
            ),
            const ListRow(
              title: 'Monthly Balance',
              subtitle: '4,850 / 5,000 credits remaining',
              showDivider: true,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

void showSecuritySettingsDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Security & Access Settings',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      content: const SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListRow(
              title: 'Access Control Model',
              subtitle: 'Roles: Admin, BHW, Parent',
              showDivider: true,
            ),
            ListRow(
              title: 'Offline Database Encryption',
              subtitle: 'SQLite Cipher AES-256 Storage',
              trailing: Icon(Icons.lock, color: AppColors.success),
              showDivider: true,
            ),
            ListRow(
              title: 'Session Inactivity Timeout',
              subtitle: '30 Days with auto-refresh token',
              showDivider: true,
            ),
            ListRow(
              title: 'Audit Trail',
              subtitle: 'All record modifications logged',
              showDivider: true,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

void showAdminReportModal(
  BuildContext context, {
  required String title,
  required String reportText,
  required String csvData,
}) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const Icon(Icons.assessment, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Generated: ${DateFormat('MMMM d, yyyy h:mm a').format(DateTime.now())}',
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                reportText,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
        FilledButton.icon(
          icon: const Icon(Icons.file_download, size: 16),
          label: const Text('Copy CSV'),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: csvData));
            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('CSV report copied to clipboard')),
            );
          },
        ),
      ],
    ),
  );
}

class _AdminMiniStatCard extends StatelessWidget {
  const _AdminMiniStatCard({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: Colors.grey[700]),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
