# Code Review – אבטחה והגנה מפני Cyber Attacks

תאריך: פברואר 2025  
סקירת אבטחה: שינוי מחירים, אימות, הזרקות, DoS, סודות, ו־best practices.

---

## 1. תיקונים שבוצעו

### 1.1 הגנה משינוי מחירים (Price Tampering)

**בעיה:** הלקוח שלח `price_snapshot` מהסל ישירות ל־DB. ניתן היה לשנות מחירים בצד הלקוח (למשל ל־0) לפני השליחה.

**תיקון:** נוצרה פונקציית RPC `create_order_from_cart` (מיגרציה 20260215000010):
- **מחירים נלקחים רק מה־DB** – לכל פריט נבצע `SELECT price FROM menu_items` לפי `menu_item_id` ו־`restaurant_id`
- הלקוח שולח רק `menu_item_id` ו־`quantity`
- בדיקת תקינות: המסעדה פתוחה, פריט שייך למסעדה, `is_available`
- הגבלת טווחים: `delivery_fee` 0–100, `eta_minutes` 5–180, `promo_discount` 0–subtotal

### 1.2 אימות JWT ב־sign-payment-request

**בעיה:** לא נבדק JWT; כל לקוח יכל לשלוח `customerId` ו־`orderId` מזויפים.

**תיקון:**
- חובה על `Authorization: Bearer <token>`
- אימות JWT דרך `supabase.auth.getUser(token)`
- וידוא `user.id === customerId` לפני המשך

### 1.3 מניעת ניצול מנוי (pre-checkout-eta)

**בעיה:** הלקוח העביר `customerId` בבקשה; ניתן היה להעביר מזהה משתמש מנוי לקבלת משלוח חינם.

**תיקון:**
- בדיקת מנוי חינם רק אם JWT תקין ו־`user.id === customerId`
- בלי JWT תקין – מחזירים ETA ודמי משלוח רגילים

### 1.4 הגבלת הנחה (validate-promo)

**בעיה:** לקוח יכול היה לשלוח `subtotal` גדול מאוד ולהגדיל הנחה.

**תיקון:**
- הגבלת `subtotal` ל־0–5000 ₪
- `discount` מחושב רק בתוך טווח זה

### 1.5 נתיבים ריקים (Router)

**בעיה:** ניווט ל־`/order/` או `/restaurant/` בלי מזהה עלול לגרום ל־crash או התנהגות לא צפויה.

**תיקון:**
- redirect מ־`/order/` ו־`/restaurant/` כאשר `id` ריק
- redirect מ־`/cart/` כאשר `restaurantId` ריק

### 1.6 הגנת קלט ב־create_order_from_cart

- אורך `delivery_address`: 5–500 תווים
- אורך `delivery_notes`: עד 500 תווים

### 1.7 Referral – Cast ל־String

**תיקון:** `refId` מ־RPC מומר בבטחה ל־String ב־auth_screen וב־loyalty_screen.

### 1.8 מניעת הרחבת הרשאות (Role Escalation)

**בעיה:** משתמש רגיל יכל לעדכן את `role` שלו ל־`admin` דרך RLS policy "Users can update own profile".

**תיקון:** Trigger `profiles_prevent_role_escalation` (מיגרציה 20260217000003) – רק admin יכול לשנות role.

### 1.9 אימות קוד הנחה ב־create_order_from_cart

**בעיה:** הלקוח יכל לשלוח `p_promo_discount` ישירות ללא קוד תקין – הזמנה בחינם.

**תיקון:** הוספת `p_promo_code` (מיגרציה 20260217000004) – אם `p_promo_discount > 0` דורש קוד תקין ב־`promo_codes`, חישוב הנחה בצד שרת.

### 1.10 handle_new_user – search_path

**תיקון:** `SET search_path = public` על הפונקציה (מיגרציה 20260217000005) – מספק Supabase security advisor.

### 1.11 מפתחות בפרודקשן

**תיקון:** `defaultValue: ''` למפתחות; ב־`kReleaseMode` אם המפתחות ריקים – `StateError`. ב־debug משתמשים ב־fallback מקומי לפיתוח.

---

## 2. אבטחת מידע – המלצות

### 2.1 Leaked Password Protection

**סטטוס:** Supabase Advisor ממליץ להפעיל.

**הפעלה:** Supabase Dashboard → Authentication → Providers → Email → הפעלת "Leaked Password Protection" (HaveIBeenPwned) – מונע שימוש בסיסמאות שנחשפו בדליפות.

### 2.2 CORS ב־Edge Functions

כרגע: `Access-Control-Allow-Origin: "*"`. מתאים לפיתוח; בפרוד כדאי להגביל ל־domain(s) של האפליקציות.

### 2.3 Rate Limiting

- **validate-promo, sign-payment-request:** יש rate limiting (Upstash)
- **pre-checkout-eta, discovery-eta, delivery-eta:** אין – שווה לשקול הוספת rate limit על קריאות חוזרות מאותו IP (דומה ל־validate-promo)

---

## 3. הגנה מפני Cyber Attacks

### 3.1 SQL Injection

- **מצב נוכחי:** שימוש ב־parameterized queries ו־RPC עם פרמטרים מוגדרים
- **סטטוס:** מוגן

### 3.2 XSS

- **מצב נוכחי:** Flutter מרנדר טקסט כ־widgets; אין HTML/JavaScript דינמי
- **סטטוס:** סיכון נמוך

### 3.3 CSRF

- **מצב נוכחי:** Supabase Auth משתמש ב־JWT; אין cookies לסשן
- **סטטוס:** מוגן יחסית

### 3.4 Auth Bypass

- **מצב נוכחי:** RLS על כל הטבלאות; `auth.uid()` משמש לכל פעולה מאומתת
- **create_order_from_cart:** `customer_id = auth.uid()` בלבד
- **סטטוס:** מוגן

### 3.5 IDOR (Insecure Direct Object Reference)

- **מצב נוכחי:** RLS מגביל גישה לפי `customer_id`, `restaurant_id`, `courier_id`
- **סטטוס:** מוגן

### 3.6 DoS

- **מצב נוכחי:** Rate limiting על validate-promo ו־sign-payment
- **המלצה:** הוספת rate limit ל־pre-checkout-eta (קריאות ל־Google Maps) ו־RPC create_order

---

## 4. טבלת סיכום

| נושא                      | חומרה   | סטטוס      |
|---------------------------|---------|------------|
| שינוי מחירים              | קריטי   | תוקן – RPC |
| JWT ב־sign-payment        | קריטי   | תוקן       |
| ניצול מנוי משלוח חינם     | בינוני  | תוקן       |
| validate-promo subtotal    | בינוני  | תוקן       |
| נתיבים ריקים             | נמוך    | תוקן       |
| אורך קלט (address, notes) | נמוך    | תוקן       |
| Referral refId cast       | נמוך    | תוקן       |
| הרחבת הרשאות (role)       | קריטי   | תוקן       |
| עקיפת קוד הנחה            | קריטי   | תוקן       |
| handle_new_user search_path | בינוני | תוקן       |
| מפתחות בפרודקשן          | בינוני  | תוקן       |
| Leaked Password Protection | בינוני  | להפעיל ב־Dashboard |
| Rate limit ל־pre-checkout  | נמוך    | המלצה      |

---

## 5. הרצת המיגרציה

להפעלת `create_order_from_cart`:

```bash
# Supabase Dashboard → SQL Editor, או:
supabase db push
```

או להריץ ידנית את `supabase/migrations/20260215000010_secure_checkout_rpc.sql`.
