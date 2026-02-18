# E2E עם Maestro על אמולטור

הרצת בדיקות E2E אוטומטיות (Maestro) על **iOS Simulator** או **Android Emulator**, בהתאם ל־[E2E_SERVER_VERIFICATION.md](E2E_SERVER_VERIFICATION.md) ו־[MASTER_DOCS.md](MASTER_DOCS.md).

---

## דרישות מקדימות

1. **Supabase**
   - מיגרציות הורצו (`supabase db push` או SQL Editor).
   - Auth → Email מופעל.

2. **משתמשי בדיקה**
   ```bash
   cd backend && node scripts/create-all-users.js
   ```
   נוצרים: `demo.customer@delivery.test`, `demo.partner@delivery.test`, `demo.courier@delivery.test`, `demo.admin@delivery.test` (סיסמאות ב־CREDENTIALS.md).

3. **מסעדה פתוחה (לבדיקת לקוח)**
   ```bash
   cd backend && node scripts/seed-demo-store.js
   ```
   נוצרת מסעדה "פיצה בראנץ" עם תפריט.

4. **Maestro + Java 17**
   - `curl -fsSL "https://get.maestro.mobile.dev" | bash` או `brew install mobile-dev-inc/tap/maestro`.
   - Java 17 ב־PATH (למשל `export PATH="$(brew --prefix)/opt/openjdk@17/bin:$PATH"`).

---

## iOS Simulator

### בניית האפליקציה והתקנה

```bash
# טעינת מפתחות מ־backend/.env
export $(grep -v '^#' backend/.env | grep -E '^SUPABASE_URL=|^SUPABASE_ANON_KEY=' | xargs)

# בנייה לסימולטור
cd apps/customer_app && flutter build ios --debug --simulator --no-codesign \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY"

# הפעלת סימולטור (אחד מהמכשירים)
xcrun simctl boot "iPhone 16"

# התקנת האפליקציה
xcrun simctl install booted build/ios/iphonesimulator/Runner.app
```

### הרצת הבדיקה המקיפה (לקוח)

```bash
cd /path/to/Delivery
export PATH="$(brew --prefix)/opt/openjdk@17/bin:$HOME/.maestro/bin:$PATH"

maestro test \
  -e MAESTRO_EMAIL=demo.customer@delivery.test \
  -e MAESTRO_PASSWORD="DemoCustomer123!" \
  .maestro/flows/full_order_flow_ios.yaml
```

**Flow זה בודק:** כניסה (Email, Password, Sign In) → דף הבית (Delivery) → בחירת מסעדה → הוספת מנה → עגלה → איסוף עצמי + מזומן → אישור הזמנה → "Order placed successfully!".

**הערה:** בסימולטור iOS הממשק לרוב באנגלית; ה־flow כתוב באנגלית (Email, Sign In, Show cart, Order, וכו').

---

## Android Emulator

אם מותקן Android Studio ו־AVD:

1. הפעל אמולטור מ־Android Studio או `flutter emulators --launch <id>`.
2. הרץ את האפליקציה על האמולטור: `./scripts/run_customer.sh` (עדכן ל־`-d <device_id>` אם צריך).
3. הרץ את ה־flow עם `appId` (עברית):
   ```bash
   maestro test \
     -e MAESTRO_EMAIL=demo.customer@delivery.test \
     -e MAESTRO_PASSWORD="DemoCustomer123!" \
     .maestro/flows/full_order_flow.yaml
   ```
   קובץ `full_order_flow.yaml` מגדיר `url` ל־Web; ל־Android יש להשתמש ב־flow עם `appId: com.delivery.customer_app` (ראה `.maestro/flows/launch_customer_app.yaml` ו־README ב־.maestro).

---

## רשימת בדיקות E2E (מתוך E2E_SERVER_VERIFICATION)

| תרחיש | מה בודקים | Flow / פעולה |
|--------|------------|--------------|
| **לקוח** | כניסה → סל → הזמנה → מעבר ל־/order/:id | `full_order_flow_ios.yaml` (iOS) |
| **שותף** | התחברות → הזמנות → Accept → Preparing → Ready | ידני או flow ייעודי (טרם הוגדר) |
| **שליח** | התחברות → Available → Take → Delivered | ידני או flow ייעודי (טרם הוגדר) |
| **אדמין** | התחברות → פרופילים/מסעדות/הזמנות | ידני |
| **Edge** | discovery-eta, pre-checkout-eta, validate-promo | `./scripts/verify_prod.sh` או curl |

---

## פתרון בעיות

- **"Email" / "התחברות" לא נראה**  
  ב־Web (Chrome) Flutter לא תמיד חושף טקסט ל־Maestro; להריץ על iOS Simulator או Android Emulator.

- **אחרי Sign In נשאר במסך כניסה**  
  וודא ש־create-all-users.js הורץ ו־demo.customer@delivery.test קיים ב־Supabase Auth. בדוק חיבור רשת ו־backend/.env.

- **"Delivery" / "All Restaurants" לא נראה אחרי כניסה**  
  וודא ש־seed-demo-store.js הורץ ויש מסעדה עם `is_open = true`. בדוק ב־Table Editor → restaurants.

- **אין אמולטור Android**  
  התקן Android Studio, צור AVD (Device Manager), ואז `flutter emulators` יזהה אותו.
