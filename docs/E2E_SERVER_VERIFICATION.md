# End-to-End Server-Side Verification

סטטוס צד שרת: Edge Functions, RLS, Backend (אופציונלי), וכל תהליך E2E.

---

## 1. Edge Functions – סיכום והתאמה ל־E2E

| Function | שימוש | Input (body) | Output | אימות |
|----------|--------|--------------|--------|--------|
| **discovery-eta** | רשימת מסעדות (ETA משוער) | `restaurantIds: string[]` | `{ eta: { [id]: minutes } }` | POST עם anon/key; אין JWT. |
| **pre-checkout-eta** | לפני תשלום: ETA + דמי משלוח | `restaurantId`, `lat?`, `lng?`, `customerId?` | `{ etaMinutes, deliveryFee }` | משתמש ב־service_role: קורא restaurants, subscriptions, כותב eta_snapshots. |
| **delivery-eta** | ETA חי למעקב משלוח | `orderId` | `{ etaMinutes?, courierLocation? }` | אין בדיקת בעלות – כל orderId תקף (UUID מקשה ניחוש). |
| **validate-promo** | אימות קוד הנחה בסל | `code`, `subtotal?` | `{ valid, discount?, error? }` | Rate limit (Upstash); קורא promo_codes ב־service_role. **usage_limit לא נאכף** – ראה סעיף 5. |
| **sign-payment-request** | Hyp: חתימת בקשת תשלום | `amount`, `orderId`, `customerId` | `{ paymentUrl?, transactionToken? }` | **JWT לא מאומת** – ראה סעיף 5. |

---

## 2. תהליכים E2E – צד שרת

### 2.1 לקוח: כניסה → סל → צ'קאאוט → הזמנה

| שלב | פעולה | צד שרת | איך לבדוק |
|-----|--------|--------|------------|
| 1 | כניסה לאפליקציה | Auth (Supabase Auth) | התחברות עם אימייל/סיסמה; פרופיל נוצר ב־handle_new_user. |
| 2 | רשימת מסעדות + ETA | `discovery-eta` (אם יש רשימת מסעדות) | POST `{ restaurantIds: ["uuid1","uuid2"] }` → מחזיר `eta` לכל id. |
| 3 | פתיחת סל / טעינת ETA ודמי משלוח | `pre-checkout-eta` (או Backend אם BACKEND_URL מוגדר) | POST `{ restaurantId, lat?, lng?, customerId? }` → `etaMinutes`, `deliveryFee`. אם יש מנוי תקף → deliveryFee 0. |
| 4 | החלת קוד הנחה | `validate-promo` | POST `{ code, subtotal }` → `valid` + `discount` או `error`. |
| 5 | שליחת הזמנה | Supabase: `orders` insert + `order_items` insert | RLS: Customer can insert orders (customer_id = auth.uid()); Insert order_items עם בדיקה ש־order שייך ל־customer. |
| 6 | ניווט להזמנה | - | לקוח עובר ל־/order/:id. |

**בדיקה:** הרץ לקוח → הוסף לסל → הזן כתובת → Place order. ודא ב־DB: שורה ב־orders (status CREATED), שורות ב־order_items; אין שגיאות RLS.

### 2.2 שותף: הזמנות → אישור/דחייה → הכנה → מוכן לאיסוף

| שלב | פעולה | צד שרת | איך לבדוק |
|-----|--------|--------|------------|
| 1 | כניסה | Auth + פרופיל role=partner | - |
| 2 | טעינת הזמנות המסעדה | `orders` SELECT | RLS: Partner can read restaurant orders (restaurant.partner_id = auth.uid()). |
| 3 | Accept | `orders` UPDATE status=CONFIRMED | RLS: Partner can update restaurant orders. |
| 4 | Reject | `orders` UPDATE status=REJECTED | אותו מדיניות. |
| 5 | Preparing | `orders` UPDATE status=PREPARING | אותו מדיניות. |
| 6 | Ready | `orders` UPDATE status=READY_FOR_PICKUP | אותו מדיניות. |

**בדיקה:** שותף → Orders → Accept → Preparing → Ready. ודא עדכון status ב־orders.

### 2.3 שליח: רשימת זמינות → לקיחת הזמנה → משלוח → נמסר

| שלב | פעולה | צד שרת | איך לבדוק |
|-----|--------|--------|------------|
| 1 | כניסה | Auth + פרופיל role=courier | - |
| 2 | רשימת משלוחים זמינים | `orders` SELECT status=READY_FOR_PICKUP, courier_id IS NULL | RLS (אחרי 20260215000009): Courier can read assigned or available orders. |
| 3 | Take | `orders` UPDATE courier_id=uid, status=OUT_FOR_DELIVERY | RLS: Courier can update when courier_id IS NULL AND status=READY_FOR_PICKUP, WITH CHECK courier_id=auth.uid(). |
| 4 | מסך משלוח פעיל | `orders` SELECT courier_id=uid, status IN (OUT_FOR_DELIVERY, READY_FOR_PICKUP) | RLS: קריאה מותרת. |
| 5 | Picked up / On the way | `orders` UPDATE status=OUT_FOR_DELIVERY (או כבר מעודכן) | RLS: עדכון מותר (courier_id=uid). |
| 6 | Delivered | `orders` UPDATE status=DELIVERED | RLS: עדכון מותר. |
| 7 | מיקום חי (אופציונלי) | `courier_locations` upsert | RLS: Courier can insert/update for courier_id=auth.uid(). |

**בדיקה:** שליח → Available → Take על הזמנה READY_FOR_PICKUP → Active → Delivered. ודא ב־DB: courier_id מתעדכן ב־Take, status עובר ל־DELIVERED.

### 2.4 אדמין

| פעולה | צד שרת | איך לבדוק |
|--------|--------|------------|
| קריאת פרופילים/מסעדות/הזמנות | RLS: is_admin() | משתמש עם role=admin רואה את כל הטבלאות הרלוונטיות. |

---

## 3. Backend (אופציונלי)

- כאשר `BACKEND_URL` מוגדר ב־customer_app: `fetchPreCheckoutEtaFromBackend` קורא ל־POST `/api/eta/pre-checkout` עם JWT.
- אם Backend מחזיר תשובה תקינה – משתמשים ב־etaMinutes ו־deliveryFee משם; אחרת נופלים ל־Edge Function `pre-checkout-eta`.

**בדיקה:** הגדר BACKEND_URL ו־JWT תקין ובדוק שהלקוח מקבל ETA/דמי משלוח מהבקאנד.

---

## 4. RLS – טבלאות ומדיניות רלוונטיות

- **profiles:** קריאה/עדכון עצמי; אדמין קורא הכל (is_admin()).
- **restaurants:** כולם קוראים פתוחות; שותף CRUD למסעדות שלו; אדמין קורא הכל.
- **orders:** לקוח מוסיף וקורא שלו; שותף קורא ומעדכן סטטוס לפי מסעדה; שליח קורא "שלי" + זמינות (READY_FOR_PICKUP, ללא שליח), ומעדכן "שלי" או claim; אדמין קורא הכל.
- **order_items:** קריאה לפי גישה להזמנה; הוספה רק עם הזמנה ש־customer_id=auth.uid().
- **courier_locations:** שליח כותב/קורא שלו; לקוח קורא רק להזמנה שלו.
- **eta_snapshots:** ללא policies – רק service_role (Edge/Backend).
- **promo_codes:** כולם קוראים; רק אדמין מנהל.
- **subscriptions:** משתמש קורא את שלו; Edge קורא ב־service_role.

מיגרציה **20260215000009_courier_claim_orders** מתקנת: שליח יכול לראות הזמנות זמינות ולבצע "Take" (עדכון courier_id + status).

---

## 5. פערים ידועים (לטפל לפני פרוד)

1. **validate-promo – usage_limit**  
   הטבלה `promo_codes` כוללת `usage_limit`, אבל ה־Edge Function לא בודק ולא מעדכן שימוש. כדי לאכוף הגבלת שימושים נדרש: טבלת רדמפשנים (למשל order→promo_code_id) או מונה גלובלי, ועדכון/בדיקה ב־validate-promo (או בשלב יצירת ההזמנה).

2. **sign-payment-request – JWT**  
   הקוד כולל TODO: "Verify JWT and that customerId matches auth.uid()". עד שלא ממומש – כל client יכול לשלוח orderId/customerId/amount. יש לאמת JWT ולקשור customerId ל־auth.uid() לפני קריאה ל־Hyp.

3. **delivery-eta – הרשאות**  
   אין בדיקה שהמבקש הוא לקוח ההזמנה או שליח. מבחינת אבטחה ה־orderId הוא UUID ולכן קשה לניחוש; אם רוצים הגנה מפורשת – להעביר JWT ולאמת ש־auth.uid() = order.customer_id או order.courier_id.

---

## 6. רשימת בדיקות E2E מומלצת

- [ ] **לקוח:** הרשמה/התחברות → סל → pre-checkout ETA → validate-promo → Place order → מעבר ל־/order/:id.
- [ ] **שותף:** התחברות → רשימת הזמנות → Accept → Preparing → Ready (הדפסה אופציונלית).
- [ ] **שליח:** התחברות → Available (רשימת READY_FOR_PICKUP) → Take → Active → Delivered; עדכון מיקום אם מופעל.
- [ ] **אדמין:** התחברות → צפייה בפרופילים/מסעדות/הזמנות.
- [ ] **Edge:** קריאות ידניות (curl/Postman) ל־discovery-eta, pre-checkout-eta, delivery-eta, validate-promo עם body מתאים.
- [ ] **RLS:** משתמשים עם role שונים (customer, partner, courier, admin) – וידוא שאין גישה לשורות לא מורשות (למשל partner לא רואה הזמנות של מסעדה של שותף אחר).

אחרי הרצת מיגרציה 20260215000009 – יש להריץ שוב את תסריט השליח (Available → Take → Delivered) ולוודא שאין שגיאות RLS.
