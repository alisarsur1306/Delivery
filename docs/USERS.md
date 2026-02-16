# משתמשי דוגמה – Delivery Platform

משתמש נפרד לכל אפליקציה. נוצרו עם: `cd backend && node scripts/create-all-users.js`  
(דורש SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY ב-backend/.env)

---

## טבלת התחברות מהירה

| אפליקציה | תפקיד | אימייל | סיסמה | הערות |
|----------|-------|--------|-------|-------|
| **customer_app** | לקוח | demo.customer@delivery.test | DemoCustomer123! | הזמנות, עגלה, מעקב |
| **partner_app** | מסעדה | demo.partner@delivery.test | DemoPartner123! | מסעדה: פיצה בראנץ |
| **courier_app** | שליח | demo.courier@delivery.test | DemoCourier123! | קבלת משלוחים, מעקב מיקום |
| **admin_app** | מנהל | demo.admin@delivery.test | DemoAdmin123! | ניהול מסעדות, הזמנות, משתמשים |

---

## פרטי התחברות להעתקה

### לקוח (customer_app)
```
אימייל: demo.customer@delivery.test
סיסמה: DemoCustomer123!
```

### מסעדה (partner_app)
```
אימייל: demo.partner@delivery.test
סיסמה: DemoPartner123!
מסעדה: פיצה בראנץ (רחוב הדוגמה 15, תל אביב)
```

### שליח (courier_app)
```
אימייל: demo.courier@delivery.test
סיסמה: DemoCourier123!
```

### מנהל (admin_app)
```
אימייל: demo.admin@delivery.test
סיסמה: DemoAdmin123!
```

---

## טבלה להעתקה (CSV-style)

```
אפליקציה,אימייל,סיסמה
customer_app,demo.customer@delivery.test,DemoCustomer123!
partner_app,demo.partner@delivery.test,DemoPartner123!
courier_app,demo.courier@delivery.test,DemoCourier123!
admin_app,demo.admin@delivery.test,DemoAdmin123!
```

---

## יצירת המשתמשים

```bash
cd backend
node scripts/create-all-users.js
```

הסקריפט יוצר:
- 4 משתמשים ב-Supabase Auth (אם לא קיימים)
- פרופילים ב-`profiles` עם role נכון
- מסעדת "פיצה בראנץ" ותפריט למשתמש המסעדה
