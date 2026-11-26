import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_theme.dart';

/// Collects the names of fields that fail validation during one
/// [FormState.validate] pass, so the form can tell the user exactly which
/// fields need attention.
///
/// Usage — one line at the submit handler:
/// ```dart
/// if (!validateFormWithWarning(context, _formKey)) return;
/// ```
/// Fields built with [AppTextField], [AdvancePhoneField] or
/// [PurokDropdownField] report themselves automatically.
class FormErrorCollector {
  final List<String> _labels = [];

  static FormErrorCollector? _active;

  List<String> get labels => List.unmodifiable(_labels);

  void report(String label) {
    final clean = label.replaceAll('*', '').trim();
    if (clean.isNotEmpty && !_labels.contains(clean)) _labels.add(clean);
  }

  void clear() => _labels.clear();

  /// Runs the form's validators. When any field fails, shows a warning that
  /// names the fields and returns false, so the caller must not submit.
  ///
  /// [extraMissing] adds fields that live outside the Form (e.g. a date chip).
  bool validate(
    BuildContext context,
    GlobalKey<FormState> formKey, {
    List<String> extraMissing = const [],
  }) {
    clear();
    // Validators run synchronously inside validate(), so fields can report
    // to this collector without any wrapper widget.
    final previous = _active;
    _active = this;
    final bool ok;
    try {
      ok = formKey.currentState?.validate() ?? false;
    } finally {
      _active = previous;
    }
    for (final f in extraMissing) {
      report(f);
    }
    if (ok && extraMissing.isEmpty) return true;
    showFormWarning(
      context,
      _labels.isEmpty ? const ['Some fields are not valid'] : _labels,
    );
    return false;
  }
}

/// Makes a [FormErrorCollector] available to the fields below it.
class FormErrorScope extends InheritedWidget {
  const FormErrorScope({
    super.key,
    required this.collector,
    required super.child,
  });

  final FormErrorCollector collector;

  static FormErrorCollector? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<FormErrorScope>()?.collector ??
      FormErrorCollector._active;

  @override
  bool updateShouldNotify(FormErrorScope oldWidget) =>
      collector != oldWidget.collector;
}

/// Standard "required" check used by every shared input.
String? requiredFieldError(String label, String? value) {
  if (value == null || value.trim().isEmpty) {
    return '${label.replaceAll('*', '').trim()} is required';
  }
  return null;
}

/// Warning shown when a form is submitted with missing or invalid fields.
void showFormWarning(BuildContext context, List<String> fields) {
  HapticFeedback.mediumImpact();
  final shown = fields.take(4).toList();
  final more = fields.length - shown.length;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const Key('form-validation-warning'),
        backgroundColor: AppColors.warning,
        duration: const Duration(seconds: 5),
        content: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Please complete the required fields',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Required fields cannot be left blank.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    shown.map((f) => '• $f').join('\n') +
                        (more > 0 ? '\n• and $more more' : ''),
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
}

/// Red asterisk marking a required field.
class RequiredMark extends StatelessWidget {
  const RequiredMark({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(left: 3),
      child: Text(
        '*',
        semanticsLabel: 'required',
        style: TextStyle(
          color: AppColors.error,
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    );
  }
}

/// Validates [formKey]; if anything is missing or invalid, shows the warning
/// naming those fields and returns false (the caller must not submit).
bool validateFormWithWarning(
  BuildContext context,
  GlobalKey<FormState> formKey, {
  List<String> extraMissing = const [],
}) =>
    FormErrorCollector().validate(context, formKey, extraMissing: extraMissing);

/// For dialogs and bottom sheets (where a snackbar would be hidden behind the
/// barrier): validates and returns an inline message naming the fields that
/// need attention, or null when the form is valid.
String? validateFormInline(GlobalKey<FormState> formKey) {
  final collector = FormErrorCollector();
  final previous = FormErrorCollector._active;
  FormErrorCollector._active = collector;
  final bool ok;
  try {
    ok = formKey.currentState?.validate() ?? false;
  } finally {
    FormErrorCollector._active = previous;
  }
  if (ok) return null;
  final fields = collector.labels;
  return fields.isEmpty
      ? 'Please correct the highlighted fields.'
      : 'Please complete the required fields: ${fields.join(', ')}.';
}
