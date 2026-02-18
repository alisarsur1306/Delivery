# Maestro E2E tests

**כל התרחישים:** ראה טבלת "כל התרחישים" ב־[docs/MAESTRO_TEST_PLAN.md](../docs/MAESTRO_TEST_PLAN.md#0-כל-התרחישים--מפת-כיסוי-להרצה-עם-maestro) – כל תרחיש ממופה ל-flow אחד (YAML).  
**הרצת כל התרחישים:** `./scripts/run_maestro_all_scenarios.sh` ([customer|partner|courier|admin|all]).  
**הרצה על אמולטור:** [docs/E2E_MAESTRO_EMULATOR.md](../docs/E2E_MAESTRO_EMULATOR.md).

**תיעוד רשמי:** [docs.maestro.dev](https://docs.maestro.dev/) · **Maestro MCP:** מוגדר ב־`.cursor/mcp.json` – [הגדרה](https://docs.maestro.dev/getting-started/maestro-mcp).

---

## הרצה

### Web (Chrome) – מומלץ לבדיקה מקומית

1. הפעל את האפליקציה: `./scripts/run_customer.sh` (רצה על פורט 8080).
2. בטרמינל אחר:
   ```bash
   maestro test -p web .maestro/flows/web_customer_app.yaml
   ```

### מובייל (אמולטור)

```bash
maestro test .maestro/flows/launch_customer_app.yaml
```

### Smoke suite מומלץ (Android)

```bash
maestro test .maestro/flows/customer_navigation_flow.yaml
maestro test .maestro/flows/partner_core_flow.yaml
maestro test .maestro/flows/courier_core_flow.yaml
maestro test .maestro/flows/admin_core_flow.yaml
```

**דרוש:** אמולטור Android או iOS Simulator מחובר. Maestro לא תומך במכשיר iOS פיזי.

- **Android:** הפעל AVD מ-Android Studio או `flutter emulators --launch <id>`
- **iOS:** הפעל סימולטור מ-Xcode (או `open -a Simulator`)

---

## Flows

| Flow | אפליקציה | פלטפורמה | תיאור |
|------|-----------|-----------|--------|
| `web_customer_app.yaml` | לקוח | Web | פותח את האפליקציה בדפדפן ולוקח צילום מסך. |
| `launch_customer_app.yaml` | לקוח | Android | פותח את האפליקציה ולוקח צילום מסך. |
| `launch_partner_app.yaml` | מסעדה | Android | פותח את אפליקציית המסעדה ולוקח צילום מסך. |
| `launch_courier_app.yaml` | שליח | Android | פותח את אפליקציית השליח ולוקח צילום מסך. |
| `launch_admin_app.yaml` | מנהל | Android | פותח את אפליקציית המנהל ולוקח צילום מסך. |
| `full_order_flow.yaml` | לקוח | Web | כניסה → מסעדה → עגלה → הזמנה (עברית). דורש אפליקציה על 8080 ו־`-e MAESTRO_EMAIL=... -e MAESTRO_PASSWORD=...`. |
| `full_order_flow_android.yaml` | לקוח | Android | כמו full_order_flow עם appId ל־Android (עברית). |
| `full_order_flow_ios.yaml` | לקוח | iOS | כמו full_order_flow עם appId ל־iOS (עברית). |
| `order_from_home_flow.yaml` | לקוח | Web / מובייל | מהדף הבית להזמנה (משתמש כבר מחובר). |
| `customer_navigation_flow.yaml` | לקוח | Android | כניסה + מעבר בין הזמנות/הנאות/פרופיל. |
| `partner_core_flow.yaml` | מסעדה | Android | כניסה + ניווט למסכים מרכזיים (הזמנות/תפריט/הגדרות). |
| `courier_core_flow.yaml` | שליח | Android | כניסה + ניווט למסכים מרכזיים (פנויים/פעיל/נגישות). |
| `admin_core_flow.yaml` | מנהל | Android | כניסה + ניווט למסכי ניהול מרכזיים. |
| `customer_profile_saved_addresses_flow.yaml` | לקוח | Android | כניסה → פרופיל → כתובות שמורות + הצהרת נגישות. |
| `customer_order_track_flow.yaml` | לקוח | Android | כניסה → הזמנות → פתיחת הזמנה → מסך סטטוס. |
| `customer_rate_order_flow.yaml` | לקוח | Android | כניסה → הזמנות → דירוג הזמנה נמסרה. |
| `partner_kds_flow.yaml` | מסעדה | Android | כניסה → KDS (חדשות/בהכנה/מוכן/בוטלו); אופציונלי: אישור והתחל הכנה. |
| `courier_take_delivery_flow.yaml` | שליח | Android | כניסה → מחובר → אקח (אם יש) → משלוח פעיל. |
| `admin_orders_assign_flow.yaml` | מנהל | Android | כניסה → הזמנות → סינון/שיוך שליח/עדכון סטטוס (smoke). |
| `admin_disputes_flow.yaml` | מנהל | Android | כניסה → תלונות → סינון. |

---

## משתמש בדיקה

להרצת `full_order_flow` / `full_order_flow_ios` השתמש במשתמש קיים, למשל:

- `demo.customer@delivery.test` / `DemoCustomer123!` (אם הרצת `backend/scripts/create-all-users.js`).

```bash
maestro test -e MAESTRO_EMAIL=demo.customer@delivery.test -e MAESTRO_PASSWORD=DemoCustomer123! .maestro/flows/full_order_flow.yaml
```

---

## הוספת flow חדש

- **Web:** השתמש ב־`url: http://...` ב־YAML. הרץ עם `maestro test -p web <flow>.yaml`.
- **מובייל:** צור קובץ עם `appId` והפקודות הרצויות. [תיעוד Maestro](https://maestro.mobile.dev/getting-started/writing-your-first-flow).

**מזהי אפליקציות:** ראה `config.yaml` ו־[MAESTRO_TEST_PLAN.md](../docs/MAESTRO_TEST_PLAN.md).
