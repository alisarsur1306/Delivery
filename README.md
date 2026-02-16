# Delivery Platform (Flutter + Supabase)

פלטפורמת משלוחים בסגנון Wolt – ארבע אפליקציות Flutter (לקוח, מסעדה, שליח, מנהל), Backend ב-Supabase ו-Node (אופציונלי).

## מבנה הפרויקט

| נתיב | תיאור |
|------|--------|
| **apps/customer_app** | אפליקציית לקוח – מסעדות, תפריט, עגלה, הזמנה, מעקב |
| **apps/partner_app** | אפליקציית מסעדה – עריכת תפריט, לוח הזמנות (KDS), מלאי |
| **apps/courier_app** | אפליקציית שליח – משימות, מעקב מיקום ברקע |
| **apps/admin_app** | פאנל מנהל – משתמשים, הזמנות, סכסוכים, אנליטיקה |
| **packages/delivery_common** | מודלים משותפים, Supabase client, auth |
| **supabase/** | מיגרציות SQL ו-Edge Functions |
| **backend/** | שרת Node + Prisma (אופציונלי) |

### אבטחה (Security)

- **הגנה משינוי מחירים:** הצ'קאאוט מתבצע דרך RPC `create_order_from_cart` שמחשב מחירים רק מה-DB. ראה [docs/CODE_REVIEW_SECURITY.md](docs/CODE_REVIEW_SECURITY.md).
- **מיגרציה נדרשת:** הרץ `supabase/migrations/20260215000010_secure_checkout_rpc.sql` לפני שימוש ב-checkout.

---

## הכנה להרצה (הכל מוכן)

### 1. Supabase – הרצת המיגרציות

הפרויקט כבר מוגדר עם:
- **URL:** `https://sxbqadziceeivwsttbjr.supabase.co`
- **Anon key:** מוגדר ב-`main.dart` של כל אפליקציה

אם עדיין לא הרצת מיגרציות על הפרויקט ב-Supabase:

1. היכנס ל-[Supabase Dashboard](https://supabase.com/dashboard) → הפרויקט.
2. עבור ל-**SQL Editor** → New query.
3. העתק והרץ את כל התוכן של הקובץ **`supabase/apply_migrations.sql`** (או הרץ את הקבצים ב-`supabase/migrations/` לפי הסדר).
4. ב-**Authentication → Providers** הפעל Email.
5. משתמש אדמין:
   - **אפשרות א' (סקריפט):** הוסף ל-`backend/.env` את `SUPABASE_URL` ו-`SUPABASE_SERVICE_ROLE_KEY` (מ-Supabase → Settings → API), ואז הרץ:
     ```bash
     cd backend && node scripts/create-admin-user.js
     ```
     הסקריפט יוצר משתמש `alisarsur1306@gmail.com` עם סיסמה זמנית (מודפסת במסך) ומגדיר אותו כאדמין.
   - **אפשרות ב':** הירשם עם אימייל באפליקציה, ואז ב-**Table Editor → profiles** עדכן את ה-`role` ל-`admin`.

6. **חנות דוגמה (מסעדה + תפריט):**
   ```bash
   cd backend && node scripts/seed-demo-store.js
   ```
   נוצר משתמש מסעדה `demopartner@gmail.com` / `DemoPartner123!` ומסעדה "פיצה בראנץ" עם תפריט. באפליקציית לקוח יופיעו המסעדות הפתוחות.

### 2. תלויות – כבר הותקנו

```bash
# Flutter (כל אפליקציה וחבילה)
cd packages/delivery_common && flutter pub get
cd apps/customer_app   && flutter pub get
cd apps/partner_app    && flutter pub get
cd apps/courier_app    && flutter pub get
cd apps/admin_app      && flutter pub get

# Backend (Node)
cd backend && npm install && npx prisma generate
```

### 3. הרצת האפליקציות

**אפליקציית לקוח**
```bash
cd apps/customer_app
flutter run
```

**אפליקציית מסעדה**
```bash
cd apps/partner_app
flutter run
```

**אפליקציית שליח**
```bash
cd apps/courier_app
flutter run
```

**פאנל מנהל**
```bash
cd apps/admin_app
flutter run
```

**Backend (אופציונלי)**
```bash
cd backend
npm run dev
```

(ה-backend מוגדר עם PostgreSQL של Supabase ב-`backend/.env`.)

**הרצה מהירה (סקריפטים)**
```bash
./scripts/run_customer.sh   # אפליקציית לקוח
./scripts/run_partner.sh    # אפליקציית מסעדה
./scripts/run_courier.sh    # אפליקציית שליח
./scripts/run_admin.sh      # פאנל מנהל
./scripts/run_backend.sh    # שרת Node
```

### 4. התקנה על מכשיר פיזי

חבר מכשיר או הפעל אמולטור, ואז:

```bash
flutter devices   # רשימת מכשירים
cd apps/customer_app
flutter run -d <device_id>
```

---

## זרימת הזמנה

- **לקוח:** הרשמה → צפייה במסעדות פתוחות → הוספה לעגלה → הזמנה (כתובת) → מעקב.
- **מסעדה:** יצירת מסעדה בהגדרות → פתיחת מסעדה → הוספת קטגוריות ופריטים → בלוח הזמנות: אישור → בהכנה → מוכן לאיסוף.
- **שליח:** התחברות → "משימות זמינות" → נטילת משלוח → יציאה למסירה → מסירה הושלמה.
- **מנהל:** כניסה עם משתמש ש-`role = admin` → צפייה בהזמנות, משתמשים, סכסוכים.

---

## העלאה ל-TestFlight (iOS)

1. **בניית IPA (אפליקציית לקוח):**
   ```bash
   cd apps/customer_app
   flutter build ipa
   ```
   לאחר הסיום: קובץ ה-IPA נמצא ב-`build/ios/ipa/` (או ה-archive ב-`build/ios/archive/Runner.xcarchive`).

2. **העלאה ל-App Store Connect:**
   - **אפשרות א' – Xcode:** פתח את Xcode → Window → Organizer → בחר את ה-archive (`Runner.xcarchive`) → **Distribute App** → **App Store Connect** → **Upload** → בחר את הצוות והפרופיל. לאחר ההעלאה, ב-[App Store Connect](https://appstoreconnect.apple.com) → TestFlight יופיע הבניין.
   - **אפשרות ב' – Transporter:** התקן את [Transporter](https://apps.apple.com/app/transporter/id1450874784) (Mac), גרור את קובץ ה-.ipa לחלון והעלה.
   - **אפשרות ג' – שורת פקודה:**  
     `xcrun altool --upload-app -f build/ios/ipa/*.ipa -t ios -u YOUR_APPLE_ID -p @keychain:AC_PASSWORD`  
     (נדרש App-Specific Password ב-Apple ID ומפתח ב-Keychain.)

3. **לפני העלאה:** וודא ב-Xcode ש-**Signing & Capabilities** מוגדר עם Development Team ו-Provisioning Profile ל-Distribution. אם מופיעה אזהרה על App Icon / Launch Image – החלף את האייקון וה-launch screen ב-`ios/Runner/Assets.xcassets`.

---

## מסמכים

- **`.cursorrules`** – כללי קוד וארכיטקטורה.
- **`docs/SPEC_ISRAEL_ECOSYSTEM.md`** – אפיון מלא למערכת ולשוק הישראלי.
- **`docs/PAYMENTS_HYP_ITA.md`** – תשלומים (Hyp) וחשבוניות (ITA).
