# דוח כיסוי Maestro E2E

תאריך בדיקה: 17 בפברואר 2026

## מצב סביבת MCP/Maestro

- בקובץ הפרויקט `./.cursor/mcp.json` מוגדר שרת `maestro` (`maestro mcp`).
- בפועל בסשן הנוכחי לא התקבלו resources מ-MCP, ולכן הבדיקה בוצעה דרך סקירת flows וקוד.
- הרצת CLI נכשלה מקומית כי חסר Java Runtime זמין ל-`maestro`.

## כיסוי קיים (עודכן)

| תחום | Flow | סטטוס |
|------|------|-------|
| Customer checkout מלא | `.maestro/flows/full_order_flow_android.yaml` | מכוסה |
| Customer ניווט ליבה | `.maestro/flows/customer_navigation_flow.yaml` | נוסף כעת |
| Customer Web smoke | `.maestro/flows/web_customer_app.yaml` | מכוסה |
| Partner פתיחה בלבד | `.maestro/flows/launch_partner_app.yaml` | מכוסה |
| Partner כניסה+ניווט | `.maestro/flows/partner_core_flow.yaml` | נוסף כעת |
| Courier פתיחה בלבד | `.maestro/flows/launch_courier_app.yaml` | מכוסה |
| Courier כניסה+ניווט | `.maestro/flows/courier_core_flow.yaml` | נוסף כעת |
| Admin פתיחה בלבד | `.maestro/flows/launch_admin_app.yaml` | מכוסה |
| Admin כניסה+ניווט | `.maestro/flows/admin_core_flow.yaml` | נוסף כעת |

## פערים שעדיין לא מכוסים מקצה לקצה

- Partner KDS מתקדם: אישור/דחייה/בהכנה/מוכן להזמנה ספציפית עם assert על שינוי סטטוס.
- Courier משלוח אמיתי: claim הזמנה, `picked up`, `delivered`, וסיבות אי-מסירה.
- Admin פעולות כתיבה: שיוך שליח, עדכון סטטוס הזמנה, עריכת משתמש, יצירה/מחיקה של קופון.
- Customer order tracking בזמן אמת: מפת שליח ועדכון ETA בזמן תזוזת סטטוסים.
- Customer rate order: תרחיש מלא למסך דירוג + בדיקת כתיבה לטבלת `order_reviews`.

## מה עודכן בפרויקט

- נוספו flows חדשים:
  - `.maestro/flows/customer_navigation_flow.yaml`
  - `.maestro/flows/partner_core_flow.yaml`
  - `.maestro/flows/courier_core_flow.yaml`
  - `.maestro/flows/admin_core_flow.yaml`
- עודכן קובץ env עבור flows:
  - `.maestro/config.yaml`
- עודכן תיעוד flows:
  - `.maestro/README.md`

## הרצה מומלצת אחרי תיקון Java/MCP

```bash
maestro test .maestro/flows/customer_navigation_flow.yaml
maestro test .maestro/flows/partner_core_flow.yaml
maestro test .maestro/flows/courier_core_flow.yaml
maestro test .maestro/flows/admin_core_flow.yaml
maestro test -e MAESTRO_EMAIL=demo.customer@delivery.test -e MAESTRO_PASSWORD=DemoCustomer123! .maestro/flows/full_order_flow_android.yaml
```
