import 'package:flutter/material.dart';
import 'package:delivery_common/delivery_common.dart';

import '../theme/design_tokens.dart';

/// Language picker widget — shows supported locales as segmented buttons.
/// Uses [localeDisplayName] from delivery_common for display names.
class LanguagePicker extends StatelessWidget {
  const LanguagePicker({
    super.key,
    required this.currentLocale,
    required this.onLocaleChanged,
    this.locales,
  });

  final Locale currentLocale;
  final ValueChanged<Locale> onLocaleChanged;

  /// Dynamic locale list from server. Falls back to [supportedLocales].
  final List<Locale>? locales;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final available = locales ?? supportedLocales;
    return Semantics(
      label: globalTranslationService.tr('common.language'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            globalTranslationService.tr('common.language'),
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: DesignTokens.spacingSm),
          SegmentedButton<String>(
            segments: [
              for (final locale in available)
                ButtonSegment<String>(
                  value: locale.languageCode,
                  label: Text(localeDisplayName(locale)),
                ),
            ],
            selected: {currentLocale.languageCode},
            onSelectionChanged: (selected) {
              final code = selected.first;
              final locale = available.firstWhere(
                (l) => l.languageCode == code,
                orElse: () => const Locale('he', 'IL'),
              );
              onLocaleChanged(locale);
            },
          ),
        ],
      ),
    );
  }
}
