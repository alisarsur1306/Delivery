# פרטי התחברות – משתמשי דוגמה

- **Backend (פרוד):** https://delivery-backend-e75e.onrender.com

## הרצת האפליקציה

**הערה**: יש להגדיר SUPABASE_URL ו-SUPABASE_ANON_KEY כמשתני סביבה לפני הרצה.

```bash
# הגדר משתני סביבה:
export SUPABASE_URL=your_supabase_url
export SUPABASE_ANON_KEY=your_anon_key

# הרץ:
./scripts/run_customer.sh
```

או ידנית עם Chrome:

```bash
cd apps/customer_app && flutter run -d chrome \
  --dart-define=SUPABASE_URL=$SUPABASE_URL \
  --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY
```

---

## טבלת התחברות מהירה

| אפליקציה   | אימייל                    | סיסמה           |
|------------|---------------------------|------------------|
| **לקוח**   | demo.customer@delivery.test | DemoCustomer123! |
| **מסעדה**  | demo.partner@delivery.test  | DemoPartner123!  |
| **שליח**   | demo.courier@delivery.test  | DemoCourier123!  |
| **מנהל**   | demo.admin@delivery.test    | DemoAdmin123!    |

---

## לקוח (customer_app)

- **אימייל:** `demo.customer@delivery.test`
- **סיסמה:** `DemoCustomer123!`

## מסעדה (partner_app)

- **אימייל:** `demo.partner@delivery.test`
- **סיסמה:** `DemoPartner123!`
- **מסעדה:** פיצה בראנץ

## שליח (courier_app)

- **אימייל:** `demo.courier@delivery.test`
- **סיסמה:** `DemoCourier123!`

## מנהל (admin_app)

- **אימייל:** `demo.admin@delivery.test`
- **סיסמה:** `DemoAdmin123!`

---

> משתמשים נוצרים ע"י: `cd backend && node scripts/create-all-users.js`  
> (דורש SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY ב-backend/.env)
