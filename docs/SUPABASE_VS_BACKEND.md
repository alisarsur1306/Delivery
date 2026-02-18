# מתי לקרוא ל-Supabase ישירות ומתי ל-Backend

**ארכיטקטורה נוכחית:** בפרוד **לא נטען ולא נבנה שרת Node נפרד**. כל צד שרת מתבצע ב-Supabase: Auth, DB, Realtime ו-**Edge Functions** (ETA, אימות קופון, תשלומים עתידיים). המסמך להלן מתאר את החלוקה; שרת Backend נפרד שמור לאופציה עתידית (קוד ב־`backend/`).

## עקרון

- **Supabase** משמש ל-Auth, CRUD ישיר על הטבלאות, ו-Realtime. האפליקציות קוראות ל-Supabase עם ה-anon key ו-JWT של המשתמש.
- **Edge Functions** מכסות את כל הלוגיקה צד שרת הנדרשת כרגע (ETA, קופונים, תשלומים – רק ב-Edge).
- **Backend (Node)** – לא בפרוד; הקוד ב־`backend/` זמין אם בעתיד יידרש שרת נפרד (לוגיקה כבדה, אינטגרציות מורכבות, תורים).

## קריאות ל-Supabase ישירות (מהאפליקציות)

| פעולה | דוגמה |
|--------|--------|
| התחברות / הרשמה | `DeliverySupabase.auth.signUp`, `signInWithPassword` |
| קריאת מסעדות פתוחות | `client.from('restaurants').select().eq('is_open', true)` |
| תפריט, הזמנות, פרופיל | `from('menu_groups')`, `from('orders')`, `from('profiles')` |
| עדכון סטטוס הזמנה | `from('orders').update({ status })` |
| Realtime (מעקב הזמנה, מיקום שליח) | `channel('orders').on('postgres_changes', ...)` |
| Edge Functions (ETA בסיסי, אימות קופון) | `client.functions.invoke('discovery-eta', ...)` |

## קריאות ל־Edge Functions (בפרוד)

| פעולה | איך |
|--------|--------|
| ETA (discovery, pre-checkout, delivery) | `client.functions.invoke('discovery-eta' | 'pre-checkout-eta' | 'delivery-eta', ...)` |
| אימות קופון | `client.functions.invoke('validate-promo', ...)` |
| תשלום (Hyp) – עתידי | Edge Function (sign-payment-request וכו') |

## אם בעתיד יופעל Backend נפרד

| פעולה | סיבה |
|--------|--------|
| ETA מתקדם (מפות, תנועה) | API keys מאובטחים, חישוב כבד |
| תשלום (Hyp / Stripe) | Webhooks, סודות, תורים |
| ניהול תורים / Background jobs | אינטגרציות מורכבות |

זרימה: האפליקציה שולחת `Authorization: Bearer <supabase_access_token>`; ה-Backend מאמת מול Supabase ומושך role מ-`profiles`. הגדרה: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` ב-`.env`; middleware שמאמת Bearer ומצרף `req.user`.
