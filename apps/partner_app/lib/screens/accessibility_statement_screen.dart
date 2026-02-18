import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

/// הצהרת נגישות – ת"י 5568 רמה AA (חוק שוויון זכויות לאנשים עם מוגבלות).
class AccessibilityStatementScreen extends StatelessWidget {
  const AccessibilityStatementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = globalTranslationService;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.tr('accessibility.title')),
        leading: Semantics(
          label: t.tr('common.back'),
          child: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
            tooltip: t.tr('common.back'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: [
          _section(
            context,
            t.tr('accessibility.commitment'),
            t.tr('accessibility.commitmentText'),
          ),
          _section(
            context,
            t.tr('accessibility.standards'),
            t.tr('accessibility.standardsText'),
          ),
          _section(
            context,
            t.tr('accessibility.features'),
            t.tr('accessibility.featuresText'),
          ),
          _section(
            context,
            t.tr('accessibility.coordinator'),
            accessibilityCoordinatorContact,
          ),
          _section(
            context,
            t.tr('accessibility.knownGaps'),
            t.tr('accessibility.knownGapsText'),
          ),
          _section(
            context,
            t.tr('accessibility.contactWays'),
            t.tr('accessibility.contactWaysText'),
          ),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title, String body) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(body, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}
