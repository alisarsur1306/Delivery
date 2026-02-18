import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final _t = globalTranslationService;

/// הצהרת נגישות – ת"י 5568 רמה AA (חוק שוויון זכויות לאנשים עם מוגבלות).
class AccessibilityStatementScreen extends StatelessWidget {
  const AccessibilityStatementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_t.tr('accessibility.title')),
        leading: Semantics(
          label: _t.tr('common.back'),
          child: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
            tooltip: _t.tr('common.back'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: [
          _section(
            context,
            _t.tr('accessibility.intro'),
            _t.tr('accessibility.intro'),
          ),
          _section(
            context,
            _t.tr('accessibility.standards'),
            _t.tr('accessibility.standardsText'),
          ),
          _section(
            context,
            _t.tr('accessibility.features'),
            '• ${_t.tr("accessibility.feature1")}\n• ${_t.tr("accessibility.feature2")}\n• ${_t.tr("accessibility.feature3")}\n• ${_t.tr("accessibility.feature4")}',
          ),
          _section(
            context,
            _t.tr('accessibility.contact'),
            accessibilityCoordinatorContact,
          ),
          _section(
            context,
            _t.tr('accessibility.lastUpdated'),
            _t.tr('accessibility.contactText'),
          ),
          _section(
            context,
            _t.tr('accessibility.contact'),
            _t.tr('accessibility.contactText'),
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
