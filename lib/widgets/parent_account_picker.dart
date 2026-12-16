import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';

class ParentAccountPicker extends ConsumerWidget {
  const ParentAccountPicker({
    super.key,
    required this.selectedId,
    required this.onChanged,
    this.labelText = 'Linked parent account (view access)',
    this.helperText,
    this.unlinkedLabel = 'Not linked yet',
  });

  final String? selectedId;
  final ValueChanged<String?> onChanged;
  final String labelText;
  final String? helperText;
  final String unlinkedLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parents = ref.watch(parentDirectoryProvider);
    final decoration = InputDecoration(
      labelText: labelText,
      prefixIcon: const Icon(Icons.family_restroom_outlined),
      helperText: helperText,
    );

    return parents.when(
      data: (items) {
        final selectedIsAvailable = items.any(
          (parent) => parent.id == selectedId,
        );
        return DropdownButtonFormField<String?>(
          initialValue: selectedId,
          isExpanded: true,
          decoration: decoration.copyWith(
            helperText: items.isEmpty
                ? 'No active parent accounts are available.'
                : helperText,
          ),
          items: [
            if (selectedId != null && !selectedIsAvailable)
              DropdownMenuItem<String?>(
                value: selectedId,
                enabled: false,
                child: Text('Current parent account unavailable'),
              ),
            DropdownMenuItem<String?>(value: null, child: Text(unlinkedLabel)),
            for (final parent in items)
              DropdownMenuItem<String?>(
                value: parent.id,
                child: Text(
                  '${parent.fullName}${parent.contactNumber != null ? ' · ${parent.contactNumber}' : ''}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: onChanged,
        );
      },
      loading: () => InputDecorator(
        decoration: decoration,
        child: const Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text('Loading parent accounts...'),
          ],
        ),
      ),
      error: (_, _) => InputDecorator(
        decoration: decoration.copyWith(
          errorText: 'Unable to load parent accounts. Please retry.',
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => ref.invalidate(parentDirectoryProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ),
      ),
    );
  }
}
