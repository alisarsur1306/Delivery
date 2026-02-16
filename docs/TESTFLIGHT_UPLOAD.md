# העלאה ל-TestFlight – כל האפליקציות

## התחל כאן (אוטומטי)

```bash
# פתח את כל ה-Archives ב-Xcode – נשאר רק ללחוץ Distribute App
./scripts/open_all_archives_for_upload.sh
```

---

## סטטוס בנייה

כל 4 האפליקציות נבנו בהצלחה. ה-Archives מוכנים:

| אפליקציה | Archive | Bundle ID |
|----------|---------|-----------|
| **לקוח** | `apps/customer_app/build/ios/archive/Runner.xcarchive` | com.delivery.customerApp |
| **מסעדה** | `apps/partner_app/build/ios/archive/Runner.xcarchive` | com.delivery.partnerApp |
| **שליח** | `apps/courier_app/build/ios/archive/Runner.xcarchive` | com.delivery.courierApp |
| **מנהל** | `apps/admin_app/build/ios/archive/Runner.xcarchive` | com.delivery.adminApp |

---

## דרישות מוקדמות

1. **חשבון Apple Developer** (תשלום שנתי)
2. **תעודת iOS Distribution** – ב-Xcode → Settings → Accounts → Apple ID → Manage Certificates → הוסף "Apple Distribution"
3. **Provisioning Profiles** – לכל אפליקציה צריך App ID ו-Provisioning Profile ב-[App Store Connect](https://appstoreconnect.apple.com)

---

## יצירת אפליקציות ב-App Store Connect

לפני ההעלאה, צור 4 אפליקציות ב-App Store Connect:

1. היכנס ל-[App Store Connect](https://appstoreconnect.apple.com) → **My Apps**
2. לחץ **+** → **New App**
3. צור אפליקציה אחת לכל Bundle ID:
   - `com.delivery.customerApp` – Delivery לקוח
   - `com.delivery.partnerApp` – Delivery מסעדה
   - `com.delivery.courierApp` – Delivery שליח
   - `com.delivery.adminApp` – Delivery מנהל

---

## העלאה דרך Xcode Organizer

1. פתח את ה-Archive:
   ```bash
   open apps/customer_app/build/ios/archive/Runner.xcarchive
   ```
2. Xcode ייפתח עם **Organizer**
3. בחר את ה-Archive → **Distribute App**
4. בחר **App Store Connect** → **Upload**
5. אשר את האפשרויות (סמן את כל התיבות)
6. בחר **Automatically manage signing** או את ה-Provisioning Profile המתאים
7. לחץ **Upload**

חזור על התהליך לכל ארבע האפליקציות.

---

## בנייה מחדש (כל האפליקציות)

```bash
./scripts/build_all_for_testflight.sh
```

או ידנית:

```bash
DART_DEFINES="--dart-define=SUPABASE_URL=https://sxbqadziceeivwsttbjr.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY"

cd apps/customer_app   && flutter build ipa $DART_DEFINES
cd apps/partner_app    && flutter build ipa $DART_DEFINES
cd apps/courier_app    && flutter build ipa $DART_DEFINES
cd apps/admin_app      && flutter build ipa $DART_DEFINES
```

---

## העלאה משורת הפקודה (xcrun altool)

אם יש תעודת Distribution והפרופילים מוכנים, ניתן להעלות ב-CLI:

```bash
# יצירת IPA ידנית מ-archive (אם flutter build ipa נכשל):
# Xcode → Product → Archive → Window → Organizer → Distribute App → Export

xcrun altool --upload-app -f apps/customer_app/build/ios/ipa/*.ipa -t ios \
  -u YOUR_APPLE_ID -p @keychain:AC_PASSWORD
```

**הערה:** `AC_PASSWORD` – App-Specific Password ב-Keychain (יצירה ב-[appleid.apple.com](https://appleid.apple.com)).

---

## אזהרות נוכחיות

- **App Icon / Launch Image:** כרגע מוגדר placeholder. החלף ב-`ios/Runner/Assets.xcassets`.
- **חסר תעודת Distribution:** ההרצה הנוכחית יצרה Archives אך לא IPAs – יש להשלים את תצורת Apple Developer.
