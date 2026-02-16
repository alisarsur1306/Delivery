import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// הצהרת נגישות – ת"י 5568 רמה AA (חוק שוויון זכויות לאנשים עם מוגבלות).
/// לפני השקה: עדכן את _accessibilityCoordinator בפרטים האמיתיים.
const String _accessibilityCoordinator =
    'לפניות בנושא נגישות: שם רכז הנגישות, טלפון: 00-0000000, דוא"ל: accessibility@example.com. (יש להחליף בפרטים האמיתיים לפני השקה.)';
class AccessibilityStatementScreen extends StatelessWidget {
  const AccessibilityStatementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('הצהרת נגישות'),
        leading: Semantics(
          label: 'חזרה',
          child: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
            tooltip: 'חזרה',
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: [
          _section(
            context,
            'מחויבות הארגון',
            'אנו מחויבים לאפשר שימוש שוויוני באפליקציה לאנשים עם מוגבלות, ולשפר את חוויית המשתמש עבור כלל הלקוחות.',
          ),
          _section(
            context,
            'תקן ייחוס',
            'ההתאמות בוצעו לפי תקן ישראלי ת"י 5568 לנגישות תכנים דיגיטליים ברמה AA, בהתאם לעקרונות WCAG 2.1.',
          ),
          _section(
            context,
            'אמצעים קיימים',
            '• תמיכה בקוראי מסך (TalkBack, VoiceOver)\n• ניגודיות צבעים וטקסט קריא\n• אזורי מגע מינימליים (48x48 dp)\n• ניווט לוגי ותמיכה ב-RTL',
          ),
          _section(
            context,
            'פרטי רכז נגישות',
            _accessibilityCoordinator,
          ),
          _section(
            context,
            'פערים ידועים',
            'מסמכי PDF או תכנים חיצוניים שאינם בשליטתנו עלולים שלא להיות מונגשים במלואם. נשאף לתקן בעיות שתדווחו לנו.',
          ),
          _section(
            context,
            'דרכי פנייה',
            'לדיווח על תקלת נגישות או בקשה להתאמה: צרו קשר במייל המצוין בסעיף פרטי רכז נגישות או דרך טופס הפניות באתר.',
          ),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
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
