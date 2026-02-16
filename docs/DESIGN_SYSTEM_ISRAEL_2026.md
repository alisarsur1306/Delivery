# מערכת העיצוב – ישראל 2026

סיכום הפרקטיקות המיושמות בפרויקט Delivery בהתאם למדריך UI/UX לשוק הישראלי (2026).

## צבעים סמנטיים

העיצוב משתמש ב-`ColorScheme` (Material 3) עם שמות תפקיד: Primary, On-Primary, Secondary, Surface, Error, Outline. הצבעים נגזרים מ-`ColorScheme.fromSeed` עם `seedColor` שונה לכל אפליקציה (customer: blue, partner: green, courier: orange, admin: indigo). מצב כהה (Dark Mode) מופעל דרך `ThemeMode.system` ו-`darkTheme`.

**מימוש:** [packages/delivery_ui/lib/theme/app_theme.dart](packages/delivery_ui/lib/theme/app_theme.dart).

## טיפוגרפיה

- **כותרות וכפתורים:** Heebo (גיאומטרי, קריא).
- **גוף טקסט:** Assistant (רך, ידידותי).
- **גובה שורה:** 1.4 (כ־30–40% יותר מאנגלית) לשיפור קריאות עברית.

סולם גדלים: Display, Headline, Title, Body, Label – דרך `ThemeData.textTheme`.

## RTL וכיווניות

- **Padding/Margin:** רק `EdgeInsetsDirectional` (start/end). אין `EdgeInsets.only(left/right)` לריווח אופקי.
- **Alignment:** `AlignmentDirectional.centerStart/centerEnd`.
- **אייקונים כיווניים** (חץ חזרה): משתקפים אוטומטית ב-RTL. אייקונים סימטריים (בית, משתמש, עגלה) ואייקוני מדיה (Play/Pause) – לא לשקף.

**תיעוד:** [docs/UI_RTL.md](UI_RTL.md).

## נגישות (ת"י 5568 / WCAG 2.1 רמה AA)

- **תוויות סמנטיות:** לכל כפתור/אייקון אינטראקטיבי – `semanticLabel` בעברית (למשל "עגלת קניות", "התנתק").
- **אזורי מגע:** מינימום 48×48 dp – מוגדר ב-Theme עבור `FilledButton` ו-`IconButton`.
- **ניגודיות:** שימוש ב-Theme (צבעי טקסט על רקע) תוך שמירה על ניגוד מספק.
- **הצהרת נגישות:** מסך/סעיף עם המבנה הנדרש (מחויבות, תקן, אמצעים, רכז נגישות, פערים, דרכי פנייה). תבנית: [docs/ACCESSIBILITY_STATEMENT_TEMPLATE.md](ACCESSIBILITY_STATEMENT_TEMPLATE.md).

## Empty States ומסכי שגיאה

- **EmptyState** (delivery_ui): אייקון, כותרת, תת-כותרת, כפתור CTA אופציונלי. שימוש: "אין מסעדות פתוחות", "אין הזמנות", "הסל ריק".
- **ErrorRetryState**: הודעת שגיאה וכפתור "נסה שוב" – לשימוש ב-error branch של טעינות.

## צ'ק-ליסט להשקה

ראה [docs/LAUNCH_CHECKLIST_ISRAEL_2026.md](LAUNCH_CHECKLIST_ISRAEL_2026.md).
