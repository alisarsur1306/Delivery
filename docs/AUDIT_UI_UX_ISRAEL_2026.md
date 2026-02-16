# בדיקה מקיפה – UI/UX Strategy Israel 2026 + Food Delivery Design

מסמך זה משלב את **ui-ux-strategy-israel-2026** (אסטרטגיה, תאימות, נגישות) ו-**food-delivery-design** (עיצוב מסכים, השראה Figma, מימוש Flutter) לצורך בדיקה ויישום.

---

## שילוב שני הסוכן-משנה

| סוכן | תפקיד | מתי להשתמש |
|------|-------|------------|
| **ui-ux-strategy-israel-2026** | אסטרטגיה, תאימות ת"י 5568, RTL, Design System, Bento Grids | בדיקות תאימות, תיקון הפרות, ארכיטקטורת עיצוב |
| **food-delivery-design** | עיצוב מסכים, השראה מ-Figma, מימוש Flutter עם delivery_ui | עיצוב מסכים חדשים, שדרוג UX, wireframes, קוד Flutter |

**זרימת עבודה מומלצת:** בעת עיצוב מסך חדש – הפעל קודם את **food-delivery-design** לסקיצה ומימוש; אחר כך **ui-ux-strategy-israel-2026** לבדיקת תאימות RTL ונגד ת"י 5568.

---

## 1. RTL וכיווניות

### עומד בתקן
- כל 4 האפליקציות: `Directionality` + `locale: he-IL`
- אין `Alignment.centerLeft` / `centerRight`

### הפרה – תיקון חובה
**קובץ:** [apps/admin_app/lib/screens/restaurants_screen.dart](apps/admin_app/lib/screens/restaurants_screen.dart) (שורות 131–133)

```dart
// כיום (שגוי):
padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 16 + ...)

// תיקון:
padding: EdgeInsetsDirectional.fromSTEB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
```

**food-delivery-design:** בעת עיצוב מסכים חדשים – תמיד `EdgeInsetsDirectional` ו-`AlignmentDirectional`. ראה [docs/UI_RTL.md](UI_RTL.md).

---

## 2. נגישות (ת"י 5568)

### עומד בתקן
- Theme: 48×48 dp ל-FilledButton ו-IconButton
- חלק מה-IconButtons כוללים `semanticLabel`

### פערים – תוויות סמנטיות
הוסף `semanticLabel` בעברית לכל IconButton חסר:

| אפליקציה | קובץ | רכיב | תווית מומלצת |
|----------|------|------|--------------|
| customer | home_screen | IconButton (מתנות) | `'הנאות ונאמנות'` |
| customer | restaurant_menu_screen | עגלה, הוסף/הסר | `'עגלת קניות'`, `'הוסף'`, `'הסר'` |
| customer | auth_screen | visibility toggle | `'הצג/הסתר סיסמה'` |
| customer | cart_screen | הוסף/הסר | `'הוסף יחידה'`, `'הסר יחידה'` |
| customer | loyalty_screen | חזרה | `'חזרה'` |
| partner | home_screen | logout | `'התנתק'` |
| partner | orders_screen | print | `'הדפסת קבלה'` |
| partner | menu_editor_screen | 10+ IconButtons | לכל אחד תווית מתאימה |
| admin | dashboard_screen | logout | `'התנתק'` |
| admin | promo_screen | עריכה/מחיקה | `'עריכה'`, `'מחיקה'` |
| courier | home_screen | logout | `'התנתק'` |

**food-delivery-design:** כל מסך חדש חייב לכלול `semanticLabel` בכל IconButton ו-InkWell אינטראקטיבי.

### הצהרת נגישות
- **customer_app:** קיים – [accessibility_statement_screen.dart](apps/customer_app/lib/screens/accessibility_statement_screen.dart)
- **partner_app, courier_app, admin_app:** חסר – יש להוסיף מסך + route + קישור מהגדרות

**פרטי רכז:** להחליף placeholder (שם, טלפון, מייל) בפרטים אמיתיים לפני השקה.

---

## 3. טיפוגרפיה ו-Design System

- Heebo/Assistant, line height 1.4 – מיושם ב-[app_theme.dart](packages/delivery_ui/lib/theme/app_theme.dart)
- **food-delivery-design:** משתמש ב-delivery_ui בלבד – לא לסטות מהמערכת

---

## 4. Empty States ו-Error States

- `EmptyState`, `ErrorRetryState` – [delivery_ui](packages/delivery_ui/lib/widgets/)
- **food-delivery-design:** משתמש ברכיבים אלו; לא יוצר Empty/Error מותאמים אישית

---

## 5. סדר ביצוע מומלץ

1. **תיקון RTL** – restaurants_screen.dart
2. **הצהרת נגישות** – partner, courier, admin
3. **semanticLabel** – בכל IconButtons חסרים
4. **פרטי רכז** – עדכון ב-customer_app

---

## 6. שימוש בסוכן-משנה

```
לעיצוב מסך חדש: Use the food-delivery-design subagent to [תיאור מסך]
לבדיקת תאימות: Use the ui-ux-strategy-israel-2026 subagent to [בדיקת RTL/נגישות]
```

---

## הפניות

- [docs/UI_RTL.md](UI_RTL.md)
- [docs/DESIGN_SYSTEM_ISRAEL_2026.md](DESIGN_SYSTEM_ISRAEL_2026.md)
- [docs/LAUNCH_CHECKLIST_ISRAEL_2026.md](LAUNCH_CHECKLIST_ISRAEL_2026.md)
- [.cursor/agents/ui-ux-strategy-israel-2026.md](../.cursor/agents/ui-ux-strategy-israel-2026.md)
- [.cursor/agents/food-delivery-design.md](../.cursor/agents/food-delivery-design.md)
