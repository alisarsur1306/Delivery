# דוח בדיקת עיצוב – אפליקציית הלקוח (Customer App)

תאריך: פברואר 2026  
שיטה: בדיקה ויזואלית (Browser MCP) + סקירת קוד לכל המסכים.

---

## 1. סיכום ביצוע

| מה בוצע | סטטוס |
|---------|--------|
| בדיקה ויזואלית מסך התחברות (Browser MCP) | ✅ בוצע |
| סקירת קוד לכל המסכים והתאמה ל־delivery_ui | ✅ בוצע |
| תיקון תווית Semantics לבאנר עגלה (Home) | ✅ תוקן |
| תיקון RTL ב־AccessibilityStatementScreen | ✅ תוקן |

**הערה:** התחברות אוטומטית (Login) בדפדפן לא התאפשרה כי Flutter Web מציג את ה־UI על גבי canvas, וה־accessibility tree לא חושף refs לשדות ולכפתורים. לכן מסכים לאחר התחברות נבדקו רק דרך קוד.

---

## 2. מסכים שנבדקו

### 2.1 Auth (התחברות / הרשמה)
- **קוד:** `auth_screen.dart`  
- **עיצוב:** רקע בהיר, שדות מעוגלים (filled), כפתור "Sign In" בירוק (primary), קישור "Create Account".  
- **התאמה:** `delivery_ui` – TextInputField, LoadingButton, Semantics (מסך, שדות, כפתור הצג/הסתר סיסמה בעברית), EdgeInsetsDirectional.  
- **ת"י 5568:** אזורי מגע 48×48, תוויות נגישות.

### 2.2 Home (דף הבית)
- **קוד:** `home_screen.dart`  
- **מבנה:** Top bar (כותרת, כפתור הנאות), שורת כתובת משלוח, חיפוש, צ’יפים לקטגוריות, באנר עגלה (אם יש), גריד כרטיסי מסעדות, Bottom nav.  
- **תיקון שבוצע:** תווית ה־Semantics של באנר העגלה שונתה מ־`customer.home.loyaltyAndRewards` ל־`customer.home.cartBanner` עם `{count}`.  
- **התאמה:** Theme.colorScheme, DesignTokens, EmptyState, ErrorRetryState, RestaurantCard, FilterChip, AppBottomNavBar, Semantics על כתובת/חיפוש/קטגוריות, Directional (chevron בטפריט).

### 2.3 Restaurant Menu (תפריט מסעדה)
- **קוד:** `restaurant_menu_screen.dart`  
- **מבנה:** AppBar (שם מסעדה, כפתור עגלה עם Badge), ListView קבוצות + פריטים, כפתור "הצג עגלה" בתחתית.  
- **התאמה:** delivery_ui, EdgeInsetsDirectional, Semantics לתמונות תפריט (תיעוד ב־Phase 4.1).

### 2.4 Cart (עגלה)
- **קוד:** `cart_screen.dart`  
- **מבנה:** רשימת פריטים, כתובת, הערות, סוג הזמנה (משלוח/איסוף), אמצעי תשלום, קופון, ETA/משלוח, כפתור שליחה.  
- **התאמה:** DesignTokens, theme, טופס עם שדות מ־delivery_ui.

### 2.5 Orders (ההזמנות שלי)
- **קוד:** `orders_screen.dart`  
- **מבנה:** כרטיסי הזמנה (_OrderCard) עם StatusChip, תאריך, סכום, כפתור "הזמן שוב".  
- **התאמה:** StatusChip, DesignTokens, Semantics (מספר הזמנה), EdgeInsetsDirectional.

### 2.6 Order Track (מעקב הזמנה)
- **קוד:** `order_track_screen.dart`  
- **מבנה:** OrderStatusStepper, מפה, פרטי הזמנה, ETA.  
- **התאמה:** delivery_common flow, delivery_ui, ETA רק כאשר > 0 (תיקון Phase 1.5).

### 2.7 Profile (פרופיל)
- **קוד:** `profile_screen.dart`  
- **מבנה:** שם, טלפון, כתובות, כפתור שמירה, התנתקות, קישור להצהרת נגישות.  
- **התאמה:** TextInputField, showCustomSnackBar, Semantics, `if (!mounted) return` אחרי שמירה.

### 2.8 Rewards (הנאות ונאמנות)
- **קוד:** `loyalty_screen.dart`  
- **מבנה:** AppBar עם חזרה, ListView (חשבון נאמנות, קוד הפניה, קופונים).  
- **התאמה:** Semantics לכפתור חזרה (עברית), EdgeInsetsDirectional.

### 2.9 Accessibility Statement (הצהרת נגישות)
- **קוד:** `accessibility_statement_screen.dart`  
- **תיקון שבוצע:** `EdgeInsets.only(bottom: 20)` הוחלף ל־`EdgeInsetsDirectional.only(bottom: 20)` לעקביות RTL.  
- **התאמה:** ערכת נושא, Semantics לכפתור חזרה.

### 2.10 Rate Order (דירוג הזמנה)
- **קוד:** `rate_order_screen.dart`  
- **מבנה:** דירוג כוכבים, שדה הערה, כפתור שליחה.  
- **התאמה:** DesignTokens.spacingLg, theme, showCustomSnackBar.

---

## 3. ערכת העיצוב (delivery_ui)

| רכיב | שימוש במסכים |
|------|---------------|
| **AppTheme** | Heebo / Assistant, Material 3, 48dp מינימום מגע, primaryContainer ל־FilterChip ובאנר עגלה |
| **DesignTokens** | radiusSm/Md, spacingLg, cardShadow, normalDuration (מעברי דפים) |
| **EmptyState / ErrorRetryState** | Home, Restaurant (תפריט), Orders |
| **RestaurantCard** | Home (גריד), Semantics + PositionedDirectional ל־favorite |
| **StatusChip** | Orders, Order Track |
| **TextInputField / LoadingButton** | Auth, Profile, Cart |
| **showCustomSnackBar** | Auth, Profile, Cart, Rate |
| **OrderStatusStepper** | Order Track (delivery_common flow) |

---

## 4. RTL ו־Directional

- רוב ה־padding/margin משתמשים ב־`EdgeInsetsDirectional` או ב־`PaddingDirectional` / `EdgeInsetsDirectional.fromSTEB`.
- כיוון חץ חזרה: `Directionality` / `Icons.chevron_left` vs `chevron_right` ב־Home (באנר עגלה).
- תוקן: `accessibility_statement_screen` – החלפה ל־EdgeInsetsDirectional.

---

## 5. נגישות (ת"י 5568 / WCAG 2.1 AA)

- **Semantics:** מסך auth, שדות, כפתור הצג/הסתר סיסמה, כתובת משלוח, חיפוש, קטגוריות, באנר עגלה, כרטיס מסעדה, כפתור עגלה בתפריט, מספר הזמנה, כפתור חזרה (הנאות, הצהרת נגישות).
- **מינימום מגע:** FilledButton ו־IconButton עם minimumSize 48×48 ב־AppTheme.
- **ניגודיות:** צבעי theme (colorScheme), StatusChip עם צבעים סמנטיים.

---

## 6. המלצות להמשך

1. **בדיקה ויזואלית ידנית:** לאחר התחברות עם `demo.customer@delivery.test` לעבור על Home, תפריט מסעדה, עגלה, הזמנות, פרופיל ולוודא RTL כשהשפה עברית.
2. **אפליקציות נוספות:** לבצע סקירת עיצוב דומה ל־partner_app, courier_app, admin_app מול אותו design system.
3. **Flutter Web + MCP:** אם יידרשו בדיקות E2E אוטומטיות ב־web, לשקול Semantics מפורטים יותר או בדיקות על פלטפורמת mobile.
