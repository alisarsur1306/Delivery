# תשלומים (Hyp) וחשבוניות (ITA) – מסגרת ותיעוד

מסמך זה מתאר את הזרימה והחוזים לאינטגרציית Hyp ולעמידה ברפורמת חשבוניות (ITA). **אין לממש תשלום מלא ללא פרטי Hyp (מפתחות, סביבה)**. כל לוגיקה פיננסית וטיפול בכרטיסים – רק ב־Edge Functions (צד שרת; בפרוד אין שרת Backend נפרד).

---

## 1. זרימת Hyp (ארבעה שלבים)

### 1.1 Sign Request (יצירת בקשת תשלום)

- **מטרה**: לבנות payload מאובטח ולקבל URL (או טוקן) לדף תשלום מאובטח (Hosted Page) של Hyp.
- **מיקום**: Edge Function (לא ב-Flutter).
- **קלט (מהאפליקציה)**: `amount`, `orderId`, `customerId` (מאומת מול JWT).
- **פלט**: `{ "paymentUrl": "https://...", "transactionToken": "..." }` (או שדות דומים לפי API של Hyp).
- **הערה**: החתימה והקריאה ל-API של Hyp מתבצעות רק בצד שרת; ה-client מקבל רק URL לפתיחה.

### 1.2 Redirection (הפניה ל-Hosted Page)

- **מטרה**: המשתמש נשלח ל-Hosted Page של Hyp (PCI-compliant); אין הזנת כרטיס באפליקציה.
- **מימוש ב-Customer App**: כפתור "שלם" פותח WebView או browser (deep link / `url_launcher`) ל-`paymentUrl` שהתקבל משלב 1.

### 1.3 Success Redirect / Webhook (עדכון סטטוס)

- **מטרה**: לאחר תשלום מוצלח, Hyp מפנה ל-URL שלנו (Success Redirect) או שולח Webhook.
- **מיקום**: Edge Function או Backend endpoint שמקבל Token/סטטוס מעסקה.
- **פעולה**: עדכון `orders.payment_status` ל-`paid`, ובהתאם עדכון `orders.invoice_ref` (מזהה חשבונית/מספר הקצאה – ראה ITA).
- **אימות**: חובה לאמת חתימה/מקור הבקשה (Hyp webhook secret וכו').

### 1.4 אימות סופי (צד שרת)

- **מטרה**: לפני שחרור ההזמנה (למשל מעבר ל-CONFIRMED או הפעלת משלוח), Edge Function קורא ל-API של Hyp לאימות סופי של העסקה.
- **מיקום**: Edge Function בלבד.
- **תוצאה**: רק לאחר אימות מוצלח – עדכון סטטוס הזמנה; לא להסתמך רק על Redirect ללא אימות שרת.

---

## 2. חוזי Edge Functions (מסגרת)

השמות והממשקים הבאים משמשים כחוזה; המימוש בפועל יושלם כאשר מפתחות Hyp זמינים.

| פונקציה | תפקיד | קלט (לדוגמה) | פלט (לדוגמה) |
|---------|--------|----------------|----------------|
| `sign-payment-request` | שלב 1 | `{ "amount": number, "orderId": string, "customerId": string }` | `{ "paymentUrl": string }` |
| `hyp-webhook` או `payment-callback` | שלב 3 | גוף מה-Webhook/Redirect של Hyp | עדכון DB; תשובה 200 |
| (לוגיקה פנימית) | שלב 4 | orderId לאחר Redirect | קריאה ל-Hyp API + עדכון הזמנה |

- **אין** להעביר מספר כרטיס, CVV או פרטים רגישים מכל client ל-Edge Function; רק מזהה הזמנה, סכום ומזהה משתמש.

### משתני סביבה ל־sign-payment-request (Hyp)

כדי שהפונקציה תחזיר דף תשלום אמיתי של Hyp (במקום placeholder), הגדר ב-Supabase Dashboard → Edge Functions → Secrets:

| משתנה | תיאור |
|--------|--------|
| `HYP_API_URL` | כתובת בסיס של Hyp (למשל `https://cgmpiuat.creditguard.co.il` ל-UAT) |
| `HYP_USER` | שם משתמש ל-API |
| `HYP_PASSWORD` | סיסמת API |
| `HYP_TERMINAL_NUMBER` | מספר טרמינל |
| `HYP_MID` | מזהה סוחר (mid) |
| `HYP_REDIRECT_BASE_URL` | (אופציונלי) בסיס ל-URLs של success/error/cancel (ברירת מחדל: `https://delivery.example.com`) |

הפונקציה שולחת ל-Hyp בקשת `doDeal` עם `validation=TxnSetup` ומחזירה את `mpiHostedPageUrl` מהתשובה. ראה [Hyp Payment Page Integration](https://developers.hyp.co.il/payment-page-integration).

---

## 3. חשבוניות (ITA 2025–2026)

### 3.1 מספר הקצאה

- **חוק "חשבוניות ישראל"**: חשבונית B2B מעל סף חייבת "מספר הקצאה" ממערכת רשות המיסים (ניכוי מס תשומות).
- **ספי סכום (לפי רגולציה)**:
  - 1.1.2025: 20,000 ש"ח
  - 1.1.2026: 10,000 ש"ח
  - 1.6.2026: 5,000 ש"ח
- **משמעות**: מערכת הנהלת חשבונות (Morning, Green Invoice וכו') חייבת חיבור ב-API לרשות המיסים לקבלת מספרי הקצאה אוטומטית.

### 3.2 שימוש ב-`orders.invoice_ref`

- השדה `orders.invoice_ref` (או טבלת `invoices` עתידית) משמש לאחסון **מזהה חשבונית** או **מספר הקצאה**.
- יצירת חשבונית ואישור תשלום – **רק** ב-Edge Functions או שירות Backend, לא ב-Flutter.
- אוטומציה עתידית: יצירת חשבוניות וקבלות דרך API (JWT, Sandbox/Production) מול רשות המיסים ומערכת הנהלת חשבונות.

---

## 4. סיכום

- **Hyp**: ארבעה שלבים מתועדים (Sign Request → Redirection → Success Redirect/Webhook → אימות צד שרת); חוזי Edge Functions מוגדרים; מימוש מלא רק עם פרטי Hyp.
- **ITA**: תיעוד סף מספר הקצאה ו-`invoice_ref`; לוגיקת חשבוניות רק ב־Edge Functions.
