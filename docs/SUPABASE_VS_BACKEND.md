# מתי לקרוא ל-Supabase ישירות ומתי ל-Backend

## עקרון

- **Supabase** משמש ל-Auth, CRUD ישיר על הטבלאות, ו-Realtime. האפליקציות קוראות ל-Supabase עם ה-anon key ו-JWT של המשתמש.
- **Backend (Node)** משמש ללוגיקה כבדה, אינטגרציות צד ג' (מפות, תשלומים, Redis), ותהליכים ארוכי טווח. האפליקציות שולחות את ה-JWT של Supabase ב-Header; ה-Backend מאמת את ה-token ומושך role מ-Supabase או מ-DB.

## קריאות ל-Supabase ישירות (מהאפליקציות)

| פעולה | דוגמה |
|--------|--------|
| התחברות / הרשמה | `DeliverySupabase.auth.signUp`, `signInWithPassword` |
| קריאת מסעדות פתוחות | `client.from('restaurants').select().eq('is_open', true)` |
| תפריט, הזמנות, פרופיל | `from('menu_groups')`, `from('orders')`, `from('profiles')` |
| עדכון סטטוס הזמנה | `from('orders').update({ status })` |
| Realtime (מעקב הזמנה, מיקום שליח) | `channel('orders').on('postgres_changes', ...)` |
| Edge Functions (ETA בסיסי, אימות קופון) | `client.functions.invoke('discovery-eta', ...)` |

## קריאות ל-Backend

| פעולה | סיבה |
|--------|--------|
| ETA מתקדם (מפות, תנועה) | API keys מאובטחים, חישוב כבד |
| תשלום (Hyp / Stripe) | Webhooks, סודות, תורים |
| ניהול תורים / Background jobs | אינטגרציות מורכבות |
| אימות JWT ו-role | Backend מאמת Supabase JWT ומחזיר נתונים מותאמים |

## זרימה מומלצת

1. האפליקציה מתחברת דרך **Supabase Auth** ומקבלת session + JWT.
2. לכל קריאה ל-**Supabase** (REST, Realtime, Edge) משתמשים ב-`supabase.client` עם ה-session (ה-JWT נשלח אוטומטית).
3. לכל קריאה ל-**Backend** שולחים `Authorization: Bearer <supabase_access_token>`.
4. Backend מאמת את ה-token מול Supabase (או JWT secret של Supabase), מושך `sub` (user id) ו-role מ-`profiles`, ומבצע את הלוגיקה.

## הגדרת Backend

- `SUPABASE_URL` ו-`SUPABASE_JWT_SECRET` (או `SUPABASE_SERVICE_ROLE_KEY` לאימות) ב-`.env`.
- Middleware שמאמת את ה-Bearer token ומצרף `req.user` (id, role) לפני routes של ETA/תשלומים.
