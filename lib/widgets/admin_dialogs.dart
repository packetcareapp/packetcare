import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../config/app_theme.dart';
import '../config/constants.dart';
import '../data/locations/location_data.dart';
import '../data/mock/mock_data.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import 'common_widgets.dart';
import 'layout_widgets.dart';

void showAddBhwDialog(BuildContext context, WidgetRef ref) {
  final nameController = TextEditingController();
  final contactController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController(text: 'password123');
  String? selectedBarangayId = LocationData.defaultBarangayId;
  String? selectedPurokId;
  final formKey = GlobalKey<FormState>();
  bool loading = false;
  String? error;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setDialogState) {
        final puroks = LocationData.puroks
            .where((p) => p.barangayId == selectedBarangayId)
            .toList();
        if (selectedPurokId == null && puroks.isNotEmpty) {
          selectedPurokId = puroks.first.id;
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Register New BHW',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                  AppTextField(
                    label: 'Full Name',
                    controller: nameController,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    label: 'Contact Number',
                    controller: contactController,
                    keyboardType: TextInputType.phone,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    label: 'Email or Username',
                    controller: emailController,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    label: 'Initial Password',
                    controller: passwordController,
                    obscureText: true,
                    validator: (v) =>
                        v == null || v.length < 6 ? 'Min 6 characters' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(
                      labelText: 'Assigned Barangay',
                    ),
                    initialValue: selectedBarangayId,
                    items: LocationData.barangays
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.id,
                            child: Text(b.name),
                          ),
                        )
                        .toList(),
                    onChanged: (id) {
                      setDialogState(() {
                        selectedBarangayId = id;
                        selectedPurokId = null;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  PurokManualInputSelector(
                    barangayId: selectedBarangayId,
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
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() {
                        loading = true;
                        error = null;
                      });
                      try {
                        await ref
                            .read(authServiceProvider)
                            .register(
                              fullName: nameController.text.trim(),
                              contactNumber: contactController.text.trim(),
                              emailOrUsername: emailController.text.trim(),
                              password: passwordController.text,
                              role: UserRole.bhw,
                              barangayId: selectedBarangayId!,
                              purokId: selectedPurokId ?? '',
                            );
                        ref.invalidate(usersProvider);
                        if (context.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'BHW account registered successfully',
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
                  : const Text('Register BHW'),
            ),
          ],
        );
      },
    ),
  );
}

void showEditUserDialog(BuildContext context, WidgetRef ref, AppUser u) {
  final nameController = TextEditingController(text: u.fullName);
  final contactController = TextEditingController(text: u.contactNumber ?? '');
  final emailController = TextEditingController(
    text: u.email ?? u.username ?? '',
  );
  String? selectedBarangayId = u.barangayId;
  String? selectedPurokId = u.purokId;
  AccountStatus selectedStatus = u.status;
  final formKey = GlobalKey<FormState>();
  bool loading = false;
  String? error;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setDialogState) {
        final puroks = LocationData.puroks
            .where((p) => p.barangayId == selectedBarangayId)
            .toList();
        if (selectedPurokId != null &&
            !puroks.any((p) => p.id == selectedPurokId)) {
          selectedPurokId = puroks.isNotEmpty ? puroks.first.id : null;
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Edit ${u.role == UserRole.bhw ? "BHW" : "Parent"} Account',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                  AppTextField(
                    label: 'Full Name',
                    controller: nameController,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    label: 'Contact Number',
                    controller: contactController,
                    keyboardType: TextInputType.phone,
                    hint: '09XXXXXXXXX or +639XXXXXXXXX',
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Required';
                      if (!AppConstants.phoneRegex.hasMatch(v.trim())) {
                        return 'Enter valid PH mobile (e.g. 09171234567)';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    label: 'Email / Username',
                    controller: emailController,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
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
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(labelText: 'Barangay'),
                    initialValue: selectedBarangayId,
                    items: LocationData.barangays
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.id,
                            child: Text(b.name),
                          ),
                        )
                        .toList(),
                    onChanged: (id) {
                      setDialogState(() {
                        selectedBarangayId = id;
                        selectedPurokId = null;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  if (puroks.isNotEmpty)
                    DropdownButtonFormField<String>(
                      decoration: const InputDecoration(labelText: 'Purok'),
                      initialValue: selectedPurokId,
                      items: puroks
                          .map(
                            (p) => DropdownMenuItem(
                              value: p.id,
                              child: Text(p.name),
                            ),
                          )
                          .toList(),
                      onChanged: (id) {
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
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() {
                        loading = true;
                        error = null;
                      });
                      try {
                        final emailVal = emailController.text.trim();
                        final isEmail = emailVal.contains('@');
                        final brgy = LocationData.barangays
                            .where((b) => b.id == selectedBarangayId)
                            .firstOrNull;
                        final purok = LocationData.puroks
                            .where((p) => p.id == selectedPurokId)
                            .firstOrNull;

                        final updated = u.copyWith(
                          fullName: nameController.text.trim(),
                          contactNumber: contactController.text.trim(),
                          email: isEmail ? emailVal : u.email,
                          username: !isEmail ? emailVal : u.username,
                          status: selectedStatus,
                          barangayId: selectedBarangayId,
                          barangayName: brgy?.name ?? u.barangayName,
                          purokId: selectedPurokId,
                          purokName: purok?.name ?? u.purokName,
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
          onPressed: () {
            final newStatus = u.status == AccountStatus.active
                ? AccountStatus.disabled
                : AccountStatus.active;
            final idx = MockData.users.indexWhere((x) => x.id == u.id);
            if (idx != -1) {
              MockData.users[idx] = u.copyWith(status: newStatus);
            }
            ref.invalidate(usersProvider);
            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Account status changed to ${newStatus.name}'),
              ),
            );
          },
          child: Text(
            u.status == AccountStatus.active ? 'Deactivate' : 'Activate',
          ),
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
            if (!formKey.currentState!.validate()) return;
            final name = nameController.text.trim();
            final target =
                double.tryParse(coverageTargetController.text) ?? 85.0;
            final newBrgy = Barangay(
              id: 'brgy-${name.toLowerCase().replaceAll(' ', '-')}',
              name: name,
              municipality: LocationData.defaultMunicipality.name,
              municipalityId: LocationData.defaultMunicipalityId,
              coveragePercent: 0.0,
              childCount: 0,
            );
            LocationData.addCustomBarangay(newBrgy);
            ref.invalidate(municipalCoverageProvider);
            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Barangay $name added (Target: ${target.toStringAsFixed(0)}%)',
                ),
              ),
            );
          },
          child: const Text('Add Barangay'),
        ),
      ],
    ),
  );
}

void showBarangayDetailSheet(BuildContext context, Barangay b) {
  final newPurokController = TextEditingController();

  showModalBottomSheet(
    context: context,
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
              24,
              24,
              24 + MediaQuery.of(context).viewInsets.bottom,
            ),
            decoration: BoxDecoration(
              color: isDark
                  ? theme.colorScheme.surfaceContainerHigh
                  : Colors.white,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                                      color:
                                          theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: AppColors.error,
                              ),
                              tooltip: 'Deduct ${p.name}',
                              onPressed: () {
                                LocationData.deductPurok(p.id);
                                setSheetState(() {});
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Purok "${p.name}" deducted.'),
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  const Text(
                    'Manual Input: Add New Purok',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: newPurokController,
                          decoration: InputDecoration(
                            hintText:
                                'Enter Purok name (e.g. Purok 5, Sitio Riverside)',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                          ),
                          onSubmitted: (val) {
                            final name = val.trim();
                            if (name.isNotEmpty) {
                              LocationData.addCustomPurok(
                                barangayId: b.id,
                                name: name,
                              );
                              newPurokController.clear();
                              setSheetState(() {});
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: () {
                          final name = newPurokController.text.trim();
                          if (name.isNotEmpty) {
                            LocationData.addCustomPurok(
                              barangayId: b.id,
                              name: name,
                            );
                            newPurokController.clear();
                            setSheetState(() {});
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Purok "$name" added to ${b.name}.',
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          minimumSize: const Size(0, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text(
                          'Add',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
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
  final nameController = TextEditingController(text: child.fullName);
  final guardianController = TextEditingController(
    text: child.guardianName ?? '',
  );
  final contactController = TextEditingController(
    text: child.contactNumber ?? '',
  );
  final birthplaceController = TextEditingController(
    text: child.birthplace ?? '',
  );
  final medicalController = TextEditingController(
    text: child.birthHistory ?? '',
  );
  DateTime dob = child.dateOfBirth;
  String sex = child.sex;
  String? selectedBarangayId = child.barangayId;
  String? selectedPurokId = child.purokId;
  final formKey = GlobalKey<FormState>();
  bool loading = false;
  String? error;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSheetState) {
        final puroks = LocationData.puroks
            .where((p) => p.barangayId == selectedBarangayId)
            .toList();
        if (selectedPurokId != null &&
            !puroks.any((p) => p.id == selectedPurokId)) {
          selectedPurokId = puroks.isNotEmpty ? puroks.first.id : null;
        }

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 20, 16, 12),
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
                          crossAxisAlignment: CrossAxisAlignment.start,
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
                            AppTextField(
                              label: 'Full Name',
                              controller: nameController,
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Required'
                                  : null,
                            ),
                            const SizedBox(height: 12),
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
                            const SizedBox(height: 12),
                            AppTextField(
                              label: 'Guardian Name',
                              controller: guardianController,
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Required'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              label: 'Guardian Contact Number',
                              controller: contactController,
                              keyboardType: TextInputType.phone,
                              hint: '09XXXXXXXXX or +639XXXXXXXXX',
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return null;
                                if (!AppConstants.phoneRegex.hasMatch(v.trim())) {
                                  return 'Enter valid PH mobile (e.g. 09171234567)';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              label: 'Birthplace',
                              controller: birthplaceController,
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              decoration: const InputDecoration(
                                labelText: 'Barangay',
                              ),
                              initialValue: selectedBarangayId,
                              items: LocationData.barangays
                                  .map(
                                    (b) => DropdownMenuItem(
                                      value: b.id,
                                      child: Text(b.name),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (id) {
                                setSheetState(() {
                                  selectedBarangayId = id;
                                  selectedPurokId = null;
                                });
                              },
                            ),
                            PurokManualInputSelector(
                              barangayId: selectedBarangayId,
                              selectedPurokId: selectedPurokId,
                              onChanged: (id, name) {
                                setSheetState(() => selectedPurokId = id);
                              },
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              label: 'Medical History / Notes',
                              controller: medicalController,
                              maxLines: 2,
                            ),
                            const SizedBox(height: 24),
                            PrimaryButton(
                              label: 'Save Changes',
                              isLoading: loading,
                              onPressed: () async {
                                if (!formKey.currentState!.validate()) return;
                                setSheetState(() {
                                  loading = true;
                                  error = null;
                                });
                                try {
                                  final brgy = LocationData.barangays
                                      .where((b) => b.id == selectedBarangayId)
                                      .firstOrNull;
                                  final purok = LocationData.puroks
                                      .where((p) => p.id == selectedPurokId)
                                      .firstOrNull;

                                  final updatedChild = child.copyWith(
                                    fullName: nameController.text.trim(),
                                    dateOfBirth: dob,
                                    sex: sex,
                                    guardianName: guardianController.text
                                        .trim(),
                                    contactNumber: contactController.text
                                        .trim(),
                                    birthplace: birthplaceController.text
                                        .trim(),
                                    barangayId: selectedBarangayId,
                                    barangayName:
                                        brgy?.name ?? child.barangayName,
                                    purokId: selectedPurokId,
                                    purokName: purok?.name ?? child.purokName,
                                    birthHistory: medicalController.text.trim(),
                                  );

                                  await ref
                                      .read(dataRepositoryProvider)
                                      .updateChild(updatedChild);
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

void showDeleteChildConfirmation(
  BuildContext context,
  WidgetRef ref,
  Child child, {
  VoidCallback? onDeleted,
}) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: AppColors.error),
          SizedBox(width: 8),
          Text(
            'Delete Child Record',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
          ),
        ],
      ),
      content: Text(
        'Are you sure you want to permanently delete the record for "${child.fullName}"?\n\nAll immunization schedules, vaccination history, and defaulter tracking for this child will be permanently removed.',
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
            await ref.read(dataRepositoryProvider).deleteChild(child.id);
            ref.invalidate(childrenProvider);
            ref.invalidate(childProvider(child.id));
            ref.invalidate(coverageStatsProvider);
            ref.invalidate(municipalCoverageProvider);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Record for "${child.fullName}" deleted'),
                ),
              );
            }
            onDeleted?.call();
          },
          child: const Text('Delete'),
        ),
      ],
    ),
  );
}

void showChildRecordsSheet(BuildContext context, WidgetRef ref, Child child) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Edit Child',
                  onPressed: () {
                    Navigator.pop(ctx);
                    showEditChildSheet(context, ref, child);
                  },
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: AppColors.error,
                  ),
                  tooltip: 'Delete Child',
                  onPressed: () {
                    Navigator.pop(ctx);
                    showDeleteChildConfirmation(context, ref, child);
                  },
                ),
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
              subtitle: 'PAKETCARE',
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
              subtitle: 'Role-Based Access Control (Admin, BHW, Parent)',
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
