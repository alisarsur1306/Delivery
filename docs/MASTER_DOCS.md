# מסמך מאסטר – פלטפורמת Delivery

מסמך אחד שמאגד את כל התיעוד בפרויקט. מקור: קבצי `README.md`, `CREDENTIALS.md` ותיקיית `docs/`.

---

## תוכן עניינים

1. [README (סקירת הפרויקט)](#1-readme)
2. [CREDENTIALS (התחברות)](#2-credentials)
3. [PROD_DEPLOY (עלייה לפרוד)](#3-prod_deploy)
4. [PROD_CHECK (בדיקת Prod)](#4-prod_check)
5. [SPEC_ISRAEL_ECOSYSTEM (אפיון ישראלי)](#5-spec_israel_ecosystem)
6. [SUPABASE_VS_BACKEND](#6-supabase_vs_backend)
7. [ENVIRONMENTS](#7-environments)
8. [PAYMENTS_HYP_ITA](#8-payments_hyp_ita)
9. [מיגרציות (MIGRATION_*)](#9-migrations)
10. [ACCESSIBILITY & DESIGN](#10-accessibility--design)
11. [SENTRY_EDGE_FUNCTIONS](#11-sentry_edge_functions)
12. [SECRETS_AND_KEYS](#12-secrets_and_keys)
13. [CODE_REVIEW_SECURITY](#13-code_review_security)
14. [UI_RTL](#14-ui_rtl)
15. [העלאה לחנות / TestFlight / iOS](#15-store-testflight-ios)
16. [שגיאות נפוצות ופתרונות](#16-common-errors)
17. [מסמכים נוספים (קישורים)](#17-more-docs)

---

## 1. README

**קובץ מקור:** `README.md`

פלטפורמת משלוחים בסגנון Wolt – ארבע אפליקציות Flutter (לקוח, מסעדה, שליח, מנהל), Backend ב-Supabase ו-Node (אופציונלי).

### מבנה הפרויקט

| נתיב | תיאור |
|------|--------|
| **apps/customer_app** | אפליקציית לקוח – מסעדות, תפריט, עגלה, הזמנה, מעקב |
| **apps/partner_app** | אפליקציית מסעדה – עריכת תפריט, לוח הזמנות (KDS), מלאי |
| **apps/courier_app** | אפליקציית שליח – משימות, מעקב מיקום ברקע |
| **apps/admin_app** | פאנל מנהל – משתמשים, הזמנות, סכסוכים, אנליטיקה |
| **packages/delivery_common** | מודלים משותפים, Supabase client, auth |
| **supabase/** | מיגרציות SQL ו-Edge Functions |
| **backend/** | שרת Node + Prisma (אופציונלי) |

### אבטחה

- הגנה משינוי מחירים: הצ'קאאוט דרך RPC `create_order_from_cart` שמחשב מחירים רק מה-DB. ראה docs/CODE_REVIEW_SECURITY.md.
- מיגרציה נדרשת: הרץ את מיגרציות ה-checkout לפני שימוש.

### הכנה להרצה

1. **Supabase:** הרצת מיגרציות (SQL Editor או `supabase db push`), הפעלת Email ב-Auth, יצירת אדמין (`backend/scripts/create-admin-user.js`), seed דוגמה (`backend/scripts/seed-demo-store.js`).
2. **תלויות:** `flutter pub get` בכל app ו-package; `cd backend && npm install && npx prisma generate`.
3. **הרצה:** `./scripts/run_customer.sh`, `run_partner.sh`, `run_courier.sh`, `run_admin.sh`; אופציונלי `./scripts/run_backend.sh`.

### זרימת הזמנה

- לקוח: הרשמה → מסעדות → עגלה → הזמנה → מעקב.
- מסעדה: מסעדה → תפריט → לוח הזמנות: אישור → בהכנה → מוכן לאיסוף.
- שליח: משימות → נטילת משלוח → מסירה.
- מנהל: role=admin → הזמנות, משתמשים, סכסוכים.

### העלאה ל-TestFlight

בניית IPA: `flutter build ipa` (עם dart-define ל-Supabase). העלאה: Xcode Organizer / Transporter / `xcrun altool`. ראה docs/CUSTOMER_APP_STORE_UPLOAD.md ו-docs/TESTFLIGHT_UPLOAD.md.

---

## 2. CREDENTIALS

**קובץ מקור:** `CREDENTIALS.md`

אין שרת Backend נפרד בפרוד – האפליקציה מתחברת ל-Supabase ו-Edge Functions בלבד.

### הרצה

הגדר `SUPABASE_URL` ו-`SUPABASE_ANON_KEY` (או השתמש ב-`./scripts/run_customer.sh` שטוען מ-`backend/.env`).

### טבלת התחברות מהירה (דוגמה)

| אפליקציה | אימייל | סיסמה |
|-----------|--------|--------|
| לקוח | demo.customer@delivery.test | DemoCustomer123! |
| מסעדה | demo.partner@delivery.test | DemoPartner123! |
| שליח | demo.courier@delivery.test | DemoCourier123! |
| מנהל | demo.admin@delivery.test | DemoAdmin123! |

משתמשים נוצרים ע"י: `cd backend && node scripts/create-all-users.js` (דורש SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY ב-backend/.env).

---

## 3. PROD_DEPLOY

**קובץ מקור:** `docs/PROD_DEPLOY.md`

סדר פעולות לעלייה לפרוד: Supabase + Edge Functions + אפליקציות Flutter. שרת Node לא נטען בפרוד.

1. **פרויקט Supabase:** New Project אם צריך; שמירת Project URL, anon key, service_role, Database URI.
2. **מיגרציות ו-Auth:** `supabase link` + `supabase db push` או SQL Editor; Email provider מופעל; פריסת Edge Functions (`./scripts/deploy-edge-functions.sh`), הגדרת Secrets (SENTRY_DSN, Hyp, Upstash).
3. **סקריפטים מקומיים:** `backend/.env` עם SUPABASE_*; `node scripts/create-admin-user.js`.
4. **Flutter:** הרצה עם `--dart-define=SUPABASE_URL=...` ו-`--dart-define=SUPABASE_ANON_KEY=...` (הסקריפטים טוענים מ-.env).
5. **בדיקות:** הרץ את כל השלבים ב-PROD_CHECK.md.

אופציונלי: העלאה לחנות – docs/CUSTOMER_APP_STORE_UPLOAD.md, TESTFLIGHT_UPLOAD.md.

---

## 4. PROD_CHECK

**קובץ מקור:** `docs/PROD_CHECK.md`

רשימת בדיקה לוידוא Prod.

- **לפני:** מיגרציות הורצו, Auth → Email מופעל, `backend/.env` עם SUPABASE_*, הרצת `create-admin-user.js`.
- **בדיקה:** הרצת אפליקציית לקוח → הרשמה → וידוא ב-DB (profiles) → כניסה → כניסת אדמין באפליקציית אדמין.
- **Edge:** `./scripts/verify_prod.sh` (pre-checkout-eta ללא 401).
- אם "Admin access only" – הרץ שוב create-admin-user או עדכן profiles.role ל-admin.

---

## 5. SPEC_ISRAEL_ECOSYSTEM

**קובץ מקור:** `docs/SPEC_ISRAEL_ECOSYSTEM.md`

אפיון מערכתי – אקוסיסטם משלוחים לשוק הישראלי. ארכיטקטורה: פרוד = Supabase + Edge Functions; שרת Node לא נטען.

- **ארבעת הממשקים:** לקוח (גילוי, הזמנה, מעקב), מסעדה (KDS, תפריט), שליח (משימות, GPS), מנהל (RBAC, אנליטיקה).
- **ETA:** Discovery, Pre-checkout, Delivery – Edge Functions.
- **בינה לוגיסטית:** Bundling, ניתוב (GraphHopper עתידי), Surge, H3.
- **RTL ועברית:** Directionality, AlignmentDirectional, EdgeInsetsDirectional, גופנים.
- **DB:** PostgreSQL (Supabase), JSONB למודיפיירים, ישויות: profiles, restaurants, menu_groups, menu_items, orders, order_items, courier_locations, disputes.
- **פינטק:** Hyp (4 שלבים), ITA (מספר הקצאה, ספים), מיסוי טיפים, עוסק פטור.
- **מעקב מיקום:** Foreground Service (Android), הרשאות iOS/Android, אופטימיזציה לסוללה.
- **פרטיות (תיקון 13):** רישום מאגר, אבטחת מידע, Privacy by Design.
- **Cursor / .cursorrules:** Riverpod, Clean Architecture, תשלומים רק ב-Edge Functions.

---

## 6. SUPABASE_VS_BACKEND

**קובץ מקור:** `docs/SUPABASE_VS_BACKEND.md`

בפרוד לא נטען שרת Node. Supabase ל-Auth, CRUD, Realtime; Edge Functions ל-ETA, קופונים, תשלומים.

- **קריאות ל-Supabase:** Auth, restaurants, menu_groups, orders, profiles, Realtime, Edge Functions (discovery-eta, pre-checkout-eta, delivery-eta, validate-promo, sign-payment-request).
- **Backend נפרד:** שמור לעתיד (ETA מתקדם, Webhooks, תורים); אז Authorization: Bearer + אימות מול Supabase.

---

## 7. ENVIRONMENTS

**קובץ מקור:** `docs/ENVIRONMENTS.md`

- **Local:** Supabase מקומי או חיבור לפרויקט; מפתחות מ-Dashboard; מיגרציות ב-SQL Editor או db push.
- **Staging:** פרויקט Supabase נפרד; dart-define FLUTTER_ENV=staging.
- **Production:** פרויקט חי; סודות ב-Edge Secrets; מיגרציות אחרי CI ואישור.

---

## 8. PAYMENTS_HYP_ITA

**קובץ מקור:** `docs/PAYMENTS_HYP_ITA.md`

תשלומים (Hyp) וחשבוניות (ITA). לוגיקה פיננסית רק ב-Edge Functions.

### Hyp – 4 שלבים

1. **Sign Request:** Edge Function; קלט amount, orderId, customerId; פלט paymentUrl.
2. **Redirection:** פתיחת Hosted Page (לא כרטיס באפליקציה).
3. **Success Redirect/Webhook:** עדכון orders.payment_status, invoice_ref; אימות חתימה.
4. **אימות צד שרת:** Edge Function מאמתת מול Hyp לפני שחרור הזמנה.

### משתני סביבה ל-sign-payment-request

HYP_API_URL, HYP_USER, HYP_PASSWORD, HYP_TERMINAL_NUMBER, HYP_MID, HYP_REDIRECT_BASE_URL (אופציונלי). ראה Hyp Payment Page Integration.

### ITA

חשבונית B2B מעל סף – מספר הקצאה; ספים 2025–2026; orders.invoice_ref; לוגיקת חשבוניות רק ב-Edge Functions.

---

## 9. Migrations

### MIGRATION_PICKUP_ORDER_TYPE

**קובץ מקור:** `docs/MIGRATION_PICKUP_ORDER_TYPE.md`

אם איסוף עצמי נכשל עם PGRST202 (פונקציה לא נמצאה עם p_order_type, p_payment_method): הרץ את `supabase/migrations/20260220000001_payment_method_order_type_profile.sql` – ב-SQL Editor או `supabase db push`. אחרי ההרצה create_order_from_cart מקבל 10 פרמטרים.

### MIGRATION_RATINGS_ADDRESSES

**קובץ מקור:** `docs/MIGRATION_RATINGS_ADDRESSES.md`

מיגרציה: 20260220000002_ratings_addresses.sql (CANCELLED, order_reviews, saved_addresses, image_url ב-restaurants).

- **Cursor (MCP):** הרץ קודם `ALTER TYPE order_status ADD VALUE IF NOT EXISTS 'CANCELLED';` ואז את שאר הקובץ.
- **Dashboard:** SQL Editor → הדבק כל הקובץ → Run.
- **מחוץ ל-Dashboard:** שלח Database URL (Settings → Database → Connection string → URI).

---

## 10. Accessibility & Design

### ACCESSIBILITY_STATEMENT_TEMPLATE

**קובץ מקור:** `docs/ACCESSIBILITY_STATEMENT_TEMPLATE.md`

תבנית הצהרת נגישות ת"י 5568: מחויבות, תקן, אמצעים, פרטי רכז נגישות, פערים, דרכי פנייה. עדכון פרטי רכז: `packages/delivery_ui/lib/src/accessibility_contact.dart` – כל ארבע האפליקציות משתמשות בערך זה.

### DESIGN_SYSTEM_ISRAEL_2026

**קובץ מקור:** `docs/DESIGN_SYSTEM_ISRAEL_2026.md`

צבעים סמנטיים (ColorScheme), טיפוגרפיה (Heebo, Assistant), RTL (EdgeInsetsDirectional, AlignmentDirectional), נגישות (semanticLabel, 48×48 dp, הצהרת נגישות), EmptyState/ErrorRetryState. צ'ק-ליסט: docs/LAUNCH_CHECKLIST_ISRAEL_2026.md.

### LAUNCH_CHECKLIST_ISRAEL_2026

RTL, טיפוגרפיה, נגישות, הצהרת נגישות, Theme כהה, ניווט, לוקליזציה, BiDi – טבלת סטטוס.

---

## 11. SENTRY_EDGE_FUNCTIONS

**קובץ מקור:** `docs/SENTRY_EDGE_FUNCTIONS.md`

Edge Functions שולחות שגיאות ל-Sentry כאשר SENTRY_DSN מוגדר. הגדרה: Sentry → DSN → Supabase Dashboard → Edge Functions → Secrets → SENTRY_DSN. מקומית: supabase secrets set או .env.local.

---

## 12. SECRETS_AND_KEYS

**קובץ מקור:** `docs/SECRETS_AND_KEYS.md`

מפתחות וסודות לא באפליקציות ולא ב-delivery_common. רק ב-Supabase Edge Secrets (פרוד) או ב-backend/.env (אופציונלי). דוגמאות: SUPABASE_*, GOOGLE_MAPS_API_KEY, SENTRY_DSN, UPSTASH_*, מפתחות Hyp. לא להעלות ל-Git; להחליף מפתחות אם נחשפו.

---

## 13. CODE_REVIEW_SECURITY

**קובץ מקור:** `docs/CODE_REVIEW_SECURITY.md`

סקירת אבטחה: הגנה משינוי מחירים (create_order_from_cart – מחירים רק מ-DB), אימות JWT ב-sign-payment-request, מניעת ניצול מנוי ב-pre-checkout-eta, הגבלת הנחה ב-validate-promo, נתיבים ריקים ב-Router, הגנת קלט ב-create_order_from_cart, Referral. המלצות: Leaked Password Protection, rate limiting (Upstash), אין סודות ב-client.

---

## 14. UI_RTL

**קובץ מקור:** `docs/UI_RTL.md`

כיווניות לוגית: EdgeInsetsDirectional, AlignmentDirectional; אין left/right לריווח אופקי. אייקונים כיווניים משתקפים; סימטריים/מדיה לא. Drawer נפתח מימין ב-RTL. MaterialApp: Directionality(rtl), locale he-IL.

---

## 15. Store / TestFlight / iOS

### CUSTOMER_APP_STORE_UPLOAD

דרישות: Supabase keys, Apple Developer, Xcode, תעודת Distribution. בנייה: `./scripts/build_customer_for_stores.sh` (IPA + AAB). העלאה: Xcode Organizer, Transporter, או xcrun altool. Android: sdkmanager --licenses אם נכשל רישיון.

### TESTFLIGHT_UPLOAD

בניית כל 4 האפליקציות: `SUPABASE_URL` + `SUPABASE_ANON_KEY` ואז `./scripts/build_all_for_testflight.sh`. פתיחת Archives: `./scripts/open_all_archives_for_upload.sh` → Xcode → Distribute App. יצירת 4 אפליקציות ב-App Store Connect לפי Bundle ID.

### IOS_COMPLIANCE

Encryption: כן (HTTPS בלבד); פטור מתיעוד (standard encryption). ITSAppUsesNonExemptEncryption = false ב-Info.plist. IDFA: לא. סיכום לכל אפליקציה: Bundle ID, מיקום, הערות.

---

## 16. שגיאות נפוצות ופתרונות

**קובץ מקור:** `docs/COMMON_ERRORS_AND_FIXES.md`

מרכז פתרונות לשגיאות חוזרות:
- **42703** (column does not exist): וידוא הרצת מיגרציה; דוגמה – `restaurants.image_url`.
- **PGRST202** (function not found): הרצת מיגרציה שמעדכנת את ה-RPC (למשל create_order_from_cart עם p_order_type).
- **Policy already exists**: המיגרציה כבר הופעלה; להוסיף שינויים במיגרציה חדשה.
- **No TextDirection** (AlignmentDirectional ב-ShaderMask): שימוש ב־Alignment במקום AlignmentDirectional ב-gradient ב-paint callback. כלל: `.cursor/rules/flutter-rtl-shader-directionality.mdc`.
- **Supabase CLI** – config project: `project_id = "..."` ברמה העליונה, לא `[project] id`. כלל: `.cursor/rules/supabase-cli-config.mdc`.
- **מיגרציות:** סדר הרצה (ALTER TYPE בנפרד), דרכי הרצה (MCP, Dashboard, db push).

---

## 17. More docs

| מסמך | תיאור |
|------|--------|
| docs/COMMON_ERRORS_AND_FIXES.md | שגיאות נפוצות (42703, PGRST202, TextDirection, Supabase CLI) ופתרונות |
| docs/E2E_SERVER_VERIFICATION.md | טבלאות Edge Functions, תהליכים E2E, אימות JWT |
| docs/E2E_MAESTRO_EMULATOR.md | הרצת Maestro E2E על iOS Simulator / Android – בנייה, התקנה, דרישות (create-all-users, seed-demo-store) |
| docs/RATE_LIMITING_EDGE.md | Rate limiting (Upstash) ל-sign-payment-request, validate-promo |
| docs/SUPABASE_KEYS_UPDATE.md | עדכון מפתחות Supabase באפליקציות |
| docs/SUPABASE_AUTH_CHECK.md | בדיקת Auth ו-profiles |
| docs/MAESTRO_TEST_PLAN.md | תוכנית בדיקה מלאה – Maestro E2E (לקוח, מסעדה, שליח, מנהל) |
| docs/DESIGN_CHECK_REPORT.md | דוח בדיקת עיצוב – אפליקציית לקוח |
| docs/MANUAL_LOGIN_TEST.md | בדיקת כניסה ידנית |
| docs/LOGIN_FIX.md | תיקוני כניסה |
| docs/FIX_PROFILES_RLS_RECURSION.md | תיקון RLS ב-profiles |
| docs/USERS.md | משתמשים ורולים |
| docs/AUDIT_UI_UX_ISRAEL_2026.md | ביקורת UI/UX ישראל 2026 |
| scripts/run_all_and_login.md | הרצת כל האפליקציות והתחברות |
| .cursor/agents/*.md | סוכני Cursor (סיכום לפי צורך) |

---

### כללי Cursor (`.cursor/rules/`)

| כלל | תיאור |
|-----|--------|
| save-solutions-and-patterns.mdc | שמירה אוטומטית של פתרונות ודפוסים (תמיד מופעל) |
| flutter-rtl-shader-directionality.mdc | ShaderMask / gradient – Alignment ולא AlignmentDirectional ב-paint |
| supabase-cli-config.mdc | config.toml – project_id ברמה העליונה |

---

*עודכן: פברואר 2026. למקור המלא של כל מסמך עיין בקובץ המצוין בראש כל סעיף.*
