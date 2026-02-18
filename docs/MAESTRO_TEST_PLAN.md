# תוכנית בדיקה מלאה – Maestro E2E

מסמך מאסטר לכל בדיקות ה-E2E בפרויקט Delivery באמצעות [Maestro](https://maestro.mobile.dev/). כל התרחישים רצים כ־**Maestro flows** (YAML ב־`.maestro/flows/`).

---

## 0. כל התרחישים – מפת כיסוי (להרצה עם Maestro)

כל שורה = תרחיש אחד; כל תרחיש ממופה ל־**קובץ flow אחד (YAML)** שאפשר להריץ עם `maestro test .maestro/flows/<file>.yaml`.

| אפליקציה | תרחיש | קובץ Flow (YAML) | הערות |
|----------|--------|-------------------|--------|
| **לקוח** | פתיחת אפליקציה + צילום מסך | `launch_customer_app.yaml` | מובייל (Android/iOS עם appId). |
| **לקוח** | פתיחת אפליקציה (Web) | `web_customer_app.yaml` | רק Web; `maestro test -p web`. |
| **לקוח** | כניסה (Login) בלבד | `customer_login_ios.yaml` | אימייל + סיסמה + Sign In → Delivery. |
| **לקוח** | ניווט בין טאבים (הזמנות / הנאות / פרופיל) | `customer_navigation_flow.yaml` | כניסה → דף הבית → הזמנות, הנאות, פרופיל. |
| **לקוח** | זרימה מלאה: כניסה → מסעדה → עגלה → איסוף עצמי → הזמנה | `full_order_flow_ios.yaml` | iOS. עברית; דורש מסעדה פתוחה. |
| **לקוח** | זרימה מלאה (Android) | `full_order_flow_android.yaml` | כמו למעלה ל־Android. |
| **לקוח** | זרימה מלאה (Web) | `full_order_flow.yaml` | Web; אפליקציה על 8080. |
| **לקוח** | מהבית להזמנה (משתמש כבר מחובר) | `order_from_home_flow.yaml` | ללא כניסה; מתאים ל־Web אחרי התחברות. |
| **לקוח** | פרופיל + כתובות שמורות + הצהרת נגישות | `customer_profile_saved_addresses_flow.yaml` | כניסה → פרופיל → כתובות שמורות, הנאות → נגישות. |
| **לקוח** | הזמנות → פתיחת הזמנה → מעקב סטטוס | `customer_order_track_flow.yaml` | דורש לפחות הזמנה אחת ל־demo customer. |
| **לקוח** | הזמנות → היסטוריה → דירוג הזמנה נמסרה | `customer_rate_order_flow.yaml` | דורש הזמנה במצב DELIVERED. |
| **לקוח** | הרשמה (Sign-up) + שדות אופציונליים | `customer_signup_flow.yaml` | טופס הרשמה, קוד הפניה. |
| **לקוח** | שגיאות כניסה (סיסמה שגויה, אימייל לא קיים) | `customer_login_errors_flow.yaml` | בדיקת הודעות שגיאה. |
| **לקוח** | חיפוש מסעדות + סינון קטגוריות | `customer_search_filter_flow.yaml` | חיפוש, קטגוריות, תוצאות ריקות. |
| **לקוח** | מועדפים (הוספה/הסרה) | `customer_favorites_flow.yaml` | לב על כרטיס מסעדה. |
| **לקוח** | תפריט עם תוספות (Modifiers) | `customer_menu_modifiers_flow.yaml` | בחירת תוספת והוספה לעגלה. |
| **לקוח** | ניהול עגלה (כמויות, מחיר) | `customer_cart_management_flow.yaml` | +/- כמות, עדכון מחיר. |
| **לקוח** | קוד הנחה (תקין/לא תקין) | `customer_promo_code_flow.yaml` | הזנת קוד, אימות, הסרה. |
| **לקוח** | הזמנת משלוח (עם כתובת + דמי משלוח) | `customer_delivery_order_flow.yaml` | כתובת, ETA, הערות, הזמנה. |
| **לקוח** | ניהול כתובות שמורות (CRUD) | `customer_saved_addresses_crud_flow.yaml` | הוספה, עריכה, מחיקה, ברירת מחדל. |
| **לקוח** | נאמנות + הפניות + קופונים | `customer_loyalty_referral_flow.yaml` | נקודות, רצף, קוד הפניה, קופונים. |
| **לקוח** | החלפת עיצוב (Theme) | `customer_theme_switch_flow.yaml` | בהיר/כהה/מערכת. |
| **לקוח** | עריכת פרופיל (שם + טלפון) | `customer_profile_edit_flow.yaml` | עריכה, שמירה, שחזור. |
| **לקוח** | הזמנה חוזרת (Reorder) | `customer_reorder_flow.yaml` | היסטוריה → הזמן שוב. |
| **לקוח** | מצבים ריקים (Empty States) | `customer_empty_states_flow.yaml` | חיפוש ריק, הזמנות ריקות. |
| **לקוח** | הזמנות אחרונות + באנר עגלה | `customer_recent_orders_home_flow.yaml` | אזור "הזמנת מהם לאחרונה". |
| **לקוח** | נגישות מקיפה + הצהרת נגישות | `customer_accessibility_flow.yaml` | תוויות סמנטיות, מסך נגישות. |
| **לקוח** | E2E Smoke מלא (כל הזרימה) | `customer_full_e2e_smoke_flow.yaml` | כניסה → הזמנה → מעקב → פרופיל → נאמנות. |
| **מסעדה** | פתיחת אפליקציה | `launch_partner_app.yaml` | טעינה + צילום מסך. |
| **מסעדה** | כניסה + ניווט (הזמנות / עורך תפריט / הגדרות) | `partner_core_flow.yaml` | כניסה → בית → הזמנות, תפריט, הגדרות. |
| **מסעדה** | KDS: עמודות (חדשות/בהכנה/מוכן/בוטלו) + אופציונלי אישור והתחל הכנה | `partner_kds_flow.yaml` | כניסה → הזמנות (KDS); אופציונלי: זמן הכנה. |
| **שליח** | פתיחת אפליקציה | `launch_courier_app.yaml` | טעינה + צילום מסך. |
| **שליח** | כניסה + ניווט (משלוחים פנויים / משלוח פעיל / נגישות) | `courier_core_flow.yaml` | כניסה → פנויים, פעיל, הצהרת נגישות. |
| **שליח** | התחבר לקבלת משלוחים → אקח (אם יש) → משלוח פעיל | `courier_take_delivery_flow.yaml` | דורש הזמנות READY_FOR_PICKUP ל־"אקח". |
| **מנהל** | פתיחת אפליקציה | `launch_admin_app.yaml` | טעינה + צילום מסך. |
| **מנהל** | כניסה + ניווט (משתמשים / הזמנות / מסעדות / קופונים / תלונות) | `admin_core_flow.yaml` | כניסה → לוח בקרה → כל המסכים המרכזיים. |
| **מנהל** | הזמנות: סינון + שיוך שליח / עדכון סטטוס (smoke) | `admin_orders_assign_flow.yaml` | כניסה → כל המשלוחים → assert כפתורים. |
| **מנהל** | תלונות: רשימה + סינון לפי סוג | `admin_disputes_flow.yaml` | כניסה → תלונות → assert סינון / טפל / ריק. |

**הרצת כל התרחישים (מובייל):**

```bash
./scripts/run_maestro_all_scenarios.sh
```

או הרצה לפי אפליקציה (דוגמה – לקוח):

```bash
maestro test .maestro/flows/launch_customer_app.yaml
maestro test .maestro/flows/customer_login_ios.yaml
maestro test .maestro/flows/customer_navigation_flow.yaml
maestro test -e MAESTRO_EMAIL=demo.customer@delivery.test -e MAESTRO_PASSWORD=DemoCustomer123! .maestro/flows/full_order_flow_ios.yaml
# ... (ראו סעיף 5 לסדר מלא)
```

---

## 1. דרישות מקדימות

| דרישה | הערה |
|--------|------|
| **Maestro CLI** | `curl -Ls "https://get.maestro.mobile.dev" \| bash` או [התקנה](https://maestro.mobile.dev/getting-started/installation) |
| **אמולטור / סימולטור** | Android AVD או iOS Simulator (Maestro לא תומך במכשיר iOS פיזי) |
| **משתמשי בדיקה** | הרץ `backend/scripts/create-all-users.js` (דורש `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` ב־`backend/.env`) |
| **אפליקציה רצה (Web)** | להרצת flows על Web: `./scripts/run_customer.sh` (פורט 8080) |

### משתמשי דמו (מ־CREDENTIALS.md)

| אפליקציה | אימייל | סיסמה |
|-----------|--------|--------|
| לקוח | demo.customer@delivery.test | DemoCustomer123! |
| מסעדה | demo.partner@delivery.test | DemoPartner123! |
| שליח | demo.courier@delivery.test | DemoCourier123! |
| מנהל | demo.admin@delivery.test | DemoAdmin123! |

---

## 2. מזהי אפליקציות (App IDs)

| אפליקציה | Android (applicationId) | iOS (Bundle ID) |
|----------|-------------------------|------------------|
| **Customer** | com.delivery.customer_app | com.delivery.customerApp |
| **Partner** | com.delivery.partner_app | com.delivery.partnerApp |
| **Courier** | com.delivery.courier_app | com.delivery.courierApp |
| **Admin** | com.delivery.admin_app | com.delivery.adminApp |

משתני סביבה מוגדרים ב־`.maestro/config.yaml` (ראו סעיף 6).

---

## 3. פלטפורמות הרצה

| פלטפורמה | פקודה | הערות |
|-----------|--------|--------|
| **Web (Chrome)** | `maestro test -p web <flow>.yaml` | דורש אפליקציית Flutter Web רצה (למשל `http://localhost:8080`). כניסה (טקסט/סמנטיקה) עלולה להיכשל ב־Web כי Flutter לא חושף אלמנטים ל־Maestro – להרצה מלאה השתמש באמולטור Android. |
| **Android** | `maestro test <flow>.yaml` | ברירת מחדל. אמולטור חייב להיות מופעל. |
| **iOS** | `maestro test <flow>.yaml` | סימולטור חייב להיות מופעל. השתמש ב־flow עם `appId: com.delivery.*App` (iOS). |

---

## 4. מטריצת תרחישים וקבצי Flow

### 4.1 אפליקציית לקוח (Customer App)

| מזהה | תרחיש | קובץ Flow | Web | Android | iOS | הערות |
|------|--------|-----------|:---:|:-------:|:---:|--------|
| **C-01** | פתיחת אפליקציה + צילום מסך | `web_customer_app.yaml` | ✅ | ❌ | ❌ | רק Web. |
| **C-02** | פתיחת אפליקציה (מובייל) + צילום מסך | `launch_customer_app.yaml` | ❌ | ✅ | ❌ | appId: com.delivery.customer_app. |
| **C-03** | זרימה מלאה (Web) | `full_order_flow.yaml` | ✅ | ❌ | ❌ | עברית, כניסה עם hideKeyboard. דורש אפליקציה על 8080. |
| **C-04** | זרימה מלאה (Android) | `full_order_flow_android.yaml` | ❌ | ✅ | ❌ | עברית, כניסה עם hideKeyboard. |
| **C-05** | זרימה מלאה (iOS) | `full_order_flow_ios.yaml` | ❌ | ❌ | ✅ | עברית, כניסה עם hideKeyboard. appId: com.delivery.customerApp. |
| **C-06** | מהבית להזמנה (משתמש כבר מחובר) | `order_from_home_flow.yaml` | ✅ | ✅ | ⚠️ | ללא שלב כניסה. מתאים ל־Web אחרי התחברות ידנית. |
| **C-07** | פרופיל + כתובות שמורות + נגישות | `customer_profile_saved_addresses_flow.yaml` | ❌ | ✅ | ⚠️ | כניסה → פרופיל → כתובות שמורות, הצהרת נגישות. |
| **C-08** | מעקב הזמנה (סטטוס / דרג) | `customer_order_track_flow.yaml` | ❌ | ✅ | ⚠️ | כניסה → הזמנות → פתיחת הזמנה → מסך סטטוס. דורש הזמנה ב־DB. |
| **C-09** | דירוג הזמנה | `customer_rate_order_flow.yaml` | ❌ | ✅ | ⚠️ | כניסה → הזמנות → היסטוריה → דרג → שלח. דורש הזמנה במצב נמסרה. |
| **C-10** | הרשמה (Sign-up) | `customer_signup_flow.yaml` | ❌ | ✅ | ⚠️ | בדיקת טופס הרשמה, שדות אופציונליים, מעבר בין sign-in/sign-up. |
| **C-11** | שגיאות כניסה | `customer_login_errors_flow.yaml` | ❌ | ✅ | ⚠️ | סיסמה שגויה, אימייל לא קיים, שדות ריקים, התאוששות. |
| **C-12** | חיפוש + סינון קטגוריות | `customer_search_filter_flow.yaml` | ❌ | ✅ | ⚠️ | חיפוש מסעדות, סינון לפי קטגוריה, תוצאות ריקות. |
| **C-13** | מועדפים | `customer_favorites_flow.yaml` | ❌ | ✅ | ⚠️ | הוספה/הסרה ממועדפים על כרטיס מסעדה. |
| **C-14** | תפריט + תוספות (Modifiers) | `customer_menu_modifiers_flow.yaml` | ❌ | ✅ | ⚠️ | פתיחת מנה עם תוספות, בחירת תוספת, הוספה לעגלה. |
| **C-15** | ניהול עגלה | `customer_cart_management_flow.yaml` | ❌ | ✅ | ⚠️ | הוספה/הפחתה כמויות, עדכון מחיר, מספר פריטים. |
| **C-16** | קוד הנחה | `customer_promo_code_flow.yaml` | ❌ | ✅ | ⚠️ | הזנת קוד תקין/לא תקין, הסרת קוד, אימות מחיר. |
| **C-17** | הזמנת משלוח (עם כתובת) | `customer_delivery_order_flow.yaml` | ❌ | ✅ | ⚠️ | הזמנה במצב משלוח: כתובת, דמי משלוח, ETA, הערות. |
| **C-18** | ניהול כתובות שמורות (CRUD) | `customer_saved_addresses_crud_flow.yaml` | ❌ | ✅ | ⚠️ | הוספה, עריכה, מחיקה, ברירת מחדל. |
| **C-19** | נאמנות + הפניות | `customer_loyalty_referral_flow.yaml` | ❌ | ✅ | ⚠️ | נקודות, רצף, העתקת קוד הפניה, הזנת קוד, קופוני הפניה. |
| **C-20** | החלפת עיצוב (Theme) | `customer_theme_switch_flow.yaml` | ❌ | ✅ | ⚠️ | מעבר בין בהיר/כהה/מערכת, בדיקה ויזואלית. |
| **C-21** | עריכת פרופיל | `customer_profile_edit_flow.yaml` | ❌ | ✅ | ⚠️ | עריכת שם + טלפון, שמירה, שחזור. |
| **C-22** | הזמנה חוזרת (Reorder) | `customer_reorder_flow.yaml` | ❌ | ✅ | ⚠️ | היסטוריה → הזמן שוב → אישור → עגלה מלאה. דורש הזמנה קיימת. |
| **C-23** | מצבים ריקים (Empty States) | `customer_empty_states_flow.yaml` | ❌ | ✅ | ⚠️ | חיפוש ללא תוצאות, הזמנות ריקות, היסטוריה ריקה. |
| **C-24** | הזמנות אחרונות + באנר עגלה | `customer_recent_orders_home_flow.yaml` | ❌ | ✅ | ⚠️ | אזור "הזמנת מהם לאחרונה", באנר עגלה פעילה בדף הבית. |
| **C-25** | נגישות מקיפה | `customer_accessibility_flow.yaml` | ❌ | ✅ | ⚠️ | תוויות סמנטיות, מסך הצהרת נגישות, פרטי קשר. |
| **C-26** | E2E Smoke מלא | `customer_full_e2e_smoke_flow.yaml` | ❌ | ✅ | ⚠️ | כניסה → חיפוש → תפריט → עגלה → הזמנה → מעקב → הזמנות → פרופיל → נאמנות. |

**כניסה (כל ה-flows):** המתנה ל־`אימייל` → הזנת אימייל → `סיסמה` → סיסמה → `hideKeyboard` → לחיצה על `התחבר` → המתנה ל־`Delivery` (כותרת דף הבית).

**טקסטים עבריים לשימוש ב־assert/tap (לקוח):**

- כניסה: `אימייל`, `סיסמה`, `התחבר`
- בית: `כל המסעדות`, `דק׳` (על כרטיס מסעדה)
- תפריט: `הצג עגלה`, `הוסף כמות`
- עגלה: `השלמת הזמנה`, `איסוף עצמי`, `הזמן עכשיו`, `לאשר הזמנה?`, `הזמן`, `ההזמנה נשלחה בהצלחה!`

### 4.2 אפליקציית מסעדה (Partner App)

| מזהה | תרחיש | קובץ Flow | Web | Android | iOS | הערות |
|------|--------|-----------|:---:|:-------:|:---:|--------|
| **P-01** | פתיחת אפליקציה + צילום מסך | `launch_partner_app.yaml` | ❌ | ✅ | ✅ | אימות שהאפליקציה נטענת. |
| **P-02** | כניסה + ניווט למסכים מרכזיים | `partner_core_flow.yaml` | ❌ | ✅ | ❌ | מכסה כניסה + מעבר להזמנות/תפריט/הגדרות (כאשר זמין). |
| **P-03** | תרחיש KDS (עמודות + אופציונלי: אישור והתחל הכנה) | `partner_kds_flow.yaml` | ❌ | ✅ | ⚠️ | כניסה → הזמנות (KDS) → חדשות/בהכנה/מוכן/בוטלו; אופציונלי: בחירת זמן הכנה. |

**טקסטים עבריים (מסעדה):** `הזמנות`, `עורך תפריט`, `הגדרות`, `אישור`, `דחייה`, `בהכנה`, `מוכן`.

### 4.3 אפליקציית שליח (Courier App)

| מזהה | תרחיש | קובץ Flow | Web | Android | iOS | הערות |
|------|--------|-----------|:---:|:-------:|:---:|--------|
| **R-01** | פתיחת אפליקציה + צילום מסך | `launch_courier_app.yaml` | ❌ | ✅ | ✅ | אימות טעינה. |
| **R-02** | כניסה + ניווט למסכים מרכזיים | `courier_core_flow.yaml` | ❌ | ✅ | ❌ | מכסה כניסה + משלוחים פנויים/משלוח פעיל/נגישות. |
| **R-03** | לקיחת משלוח + משלוח פעיל (אקח / אספתי / הושלמה) | `courier_take_delivery_flow.yaml` | ❌ | ✅ | ⚠️ | כניסה → מחובר → פנויים → אקח (אם יש); משלוח פעיל. דורש הזמנות READY_FOR_PICKUP לשלב "אקח". |

**טקסטים עבריים (שליח):** `משלוחים פנויים`, `אקח`, `המשלוח הפעיל`, `אספתי - בדרך`, `הושלמה`, `מחובר`, `התחבר לקבלת משלוחים`.

### 4.4 אפליקציית מנהל (Admin App)

| מזהה | תרחיש | קובץ Flow | Web | Android | iOS | הערות |
|------|--------|-----------|:---:|:-------:|:---:|--------|
| **A-01** | פתיחת אפליקציה + צילום מסך | `launch_admin_app.yaml` | ❌ | ✅ | ✅ | אימות טעינה. |
| **A-02** | כניסה + ניווט למסכי ניהול | `admin_core_flow.yaml` | ❌ | ✅ | ❌ | כולל משתמשים/הזמנות/מסעדות/קופונים/תלונות. |
| **A-03** | הזמנות – סינון + שיוך שליח / עדכון סטטוס | `admin_orders_assign_flow.yaml` | ❌ | ✅ | ⚠️ | כניסה → כל המשלוחים → assert סינון/שיוך/עדכון סטטוס (smoke). |
| **A-04** | תלונות – רשימה + סינון | `admin_disputes_flow.yaml` | ❌ | ✅ | ⚠️ | כניסה → תלונות → סינון לפי סוג, טפל / ריק. |

**טקסטים עבריים (מנהל):** לפי תרגומי `admin.*` ב־he.json.

---

## 5. סדר הרצה מומלץ

### הרצת כל התרחישים (מובייל)

```bash
# כל התרחישים (לקוח, מסעדה, שליח, מנהל) – כל flow בתורו
./scripts/run_maestro_all_scenarios.sh

# רק אפליקציית לקוח
./scripts/run_maestro_all_scenarios.sh customer

# רק מסעדה / שליח / מנהל
./scripts/run_maestro_all_scenarios.sh partner
./scripts/run_maestro_all_scenarios.sh courier
./scripts/run_maestro_all_scenarios.sh admin
```

**הערה:** כל התרחישים ממומשים כ־**Maestro flows** (קבצי YAML ב־`.maestro/flows/`). אין פורמט PML – Maestro משתמש ב־YAML. רשימת כל התרחישים וקובץ ה-flow המקביל נמצאת בסעיף 0 למעלה.

### בדיקה יומית / לפני שחרור

1. **Customer – זרימה מלאה (Android):**  
   `maestro test -e MAESTRO_EMAIL=demo.customer@delivery.test -e MAESTRO_PASSWORD=DemoCustomer123! .maestro/flows/full_order_flow.yaml`  
   (הרץ קודם את האפליקציה על אמולטור Android.)

2. **Customer – מהבית להזמנה (Web, משתמש מחובר):**  
   התחבר ידנית ב־Chrome ל־http://localhost:8080, ואז:  
   `maestro test -p web .maestro/flows/order_from_home_flow.yaml`

3. **Partner / Courier / Admin – כניסה + ניווט ליבה:**  
   `maestro test .maestro/flows/partner_core_flow.yaml`  
   `maestro test .maestro/flows/courier_core_flow.yaml`  
   `maestro test .maestro/flows/admin_core_flow.yaml`

### בדיקה מקיפה (כל ה־flows)

```bash
# Web (Customer בלבד – האפליקציה חייבת לרוץ על 8080)
./scripts/run_customer.sh &
maestro test -p web .maestro/flows/web_customer_app.yaml
maestro test -p web .maestro/flows/order_from_home_flow.yaml

# Android – Customer
maestro test .maestro/flows/launch_customer_app.yaml
maestro test -e MAESTRO_EMAIL=demo.customer@delivery.test -e MAESTRO_PASSWORD=DemoCustomer123! .maestro/flows/full_order_flow.yaml
maestro test .maestro/flows/customer_navigation_flow.yaml
maestro test .maestro/flows/order_from_home_flow.yaml  # אם מוגדר appId ב-flow

# Android – Partner, Courier, Admin
maestro test .maestro/flows/partner_core_flow.yaml
maestro test .maestro/flows/courier_core_flow.yaml
maestro test .maestro/flows/admin_core_flow.yaml

# iOS – Customer (סימולטור)
maestro test -e MAESTRO_EMAIL=demo.customer@delivery.test -e MAESTRO_PASSWORD=DemoCustomer123! .maestro/flows/full_order_flow_ios.yaml
```

---

## 6. תצורה (`.maestro/config.yaml`)

הפרויקט מגדיר:

- **env:** מזהי אפליקציות לכל אפליקציה (Android).
- **משתני התחברות:** `MAESTRO_CUSTOMER_EMAIL/PASSWORD`, `MAESTRO_PARTNER_EMAIL/PASSWORD`, `MAESTRO_COURIER_EMAIL/PASSWORD`, `MAESTRO_ADMIN_EMAIL/PASSWORD`.
- **תאימות לאחור:** `MAESTRO_EMAIL`, `MAESTRO_PASSWORD` נשמרו עבור `full_order_flow*.yaml`.

דוגמה להרצה עם משתנים:

```bash
export MAESTRO_EMAIL=demo.customer@delivery.test
export MAESTRO_PASSWORD=DemoCustomer123!
maestro test -e MAESTRO_EMAIL=$MAESTRO_EMAIL -e MAESTRO_PASSWORD=$MAESTRO_PASSWORD .maestro/flows/full_order_flow.yaml
```

---

## 7. הרחבה עתידית

| כיוון | תיאור |
|--------|--------|
| **Partner** | KDS: זרימת דחייה מלאה, הדפסת קבלה. |
| **Courier** | אי-מסירה + סיבות (הלקוח לא בבית וכו'). |
| **Admin** | פעולות כתיבה: שיוך שליח ממשי, עדכון סטטוס, עריכת משתמש, ניהול קופונים. |
| **Customer** | מעקב הזמנה בזמן אמת עם מפה (עדכוני שליח), בדיקת תשלום באשראי. |
| **Web URL גמיש** | קבלת כתובת Web מ־env (למשל `MAESTRO_WEB_URL`) לשימוש ב־staging/prod. |
| **CI/CD** | אינטגרציה עם GitHub Actions — הרצת customer flows אוטומטית ב-PR. |

---

## 8. תוצאות הרצה ועדכוני Flows (iOS Simulator)

עדכון: הרצה על סימולטור iOS (iPhone 16 Pro). לפני שינוי בקוד – להבין את הסיבה (סמנטיקה, locale, נתונים).

**עברו:** launch_customer_app, customer_login_ios, customer_navigation_flow, customer_profile_saved_addresses_flow, customer_order_track_flow, customer_rate_order_flow, launch_partner_app, launch_courier_app, launch_admin_app.

**תיקוני flows (בלי שינוי בקוד אפליקציה):** (1) טאבים ב־Customer – ב־iOS ה־BottomNavigationBar לא חושף תווית כטקסט; ב־flows נעשה tap לפי נקודה (37%, 62%, 87% רוחב, 92% גובה). (2) full_order_flow_ios – clearState, תמיכה דו־לשונית, לחיצה על כרטיס מסעדה לפי נקודה. (3) Partner/Courier/Admin – appId ב־flow הוחלף ל־iOS Bundle ID (partnerApp, courierApp, adminApp). (4) admin/courier core – clearState ו־משתמשים|Users וכו'.

**נכשלים / תלויים בנתונים:** full_order_flow_ios (אחרי לחיצה על מסעדה לא מופיע "הצג עגלה"), partner_core_flow (מסך בית לא תואם את המחרוזות בתוך 30s), courier_core_flow (מסך בית אחרי כניסה), admin_core_flow (לחיצה על משתמשים לא מוצאת אלמנט).

---

## 9. Maestro MCP (בפרויקט)

בפרויקט מוגדר **Maestro MCP** בקובץ `.cursor/mcp.json`. לאחר הפעלת השרת ב־Cursor (Settings → MCP) ניתן להריץ flows ולהשתמש בכלי Maestro ישירות מהצ'אט/Agent.

- **תיעוד:** [Maestro MCP | docs.maestro.dev](https://docs.maestro.dev/getting-started/maestro-mcp)
- **דרישות:** Maestro CLI מותקן, Java (למשל OpenJDK 17) – ה־`JAVA_HOME` מוגדר ב־mcp.json לנתיב Homebrew.

---

## 10. קישורים

- [תיעוד Maestro](https://docs.maestro.dev/) (רשמי)
- [כתיבת Flow](https://maestro.mobile.dev/getting-started/writing-your-first-flow)
- [הרצת בדיקות – README ב־.maestro](../.maestro/README.md)
- [משתמשי דמו – CREDENTIALS.md](../CREDENTIALS.md)
- [מסמך מאסטר – MASTER_DOCS.md](MASTER_DOCS.md)
