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

## העלאה ישירה ל-TestFlight (סקריפט)

```bash
# אופציה 1: Apple ID + סיסמה ייעודית (משתנה סביבה)
export APPLE_ID=your_email@example.com
export APPLE_APP_SPECIFIC_PASSWORD=xxxx-xxxx-xxxx-xxxx
./scripts/upload_customer_to_testflight.sh

# אופציה 2: Apple ID + סיסמה ב-Keychain (שם רשומה: AC_PASSWORD)
# צור App-Specific Password ב-[appleid.apple.com](https://appleid.apple.com) ושמור ב-Keychain Access בשם AC_PASSWORD
export APPLE_ID=your_email@example.com
./scripts/upload_customer_to_testflight.sh

# אופציה 3: API Key מ-App Store Connect (Users and Access → Keys)
# שים את קובץ ה-.p8 ב־~/.appstoreconnect/private_keys/
export APPLE_API_KEY_ID=XXXXXXXXXX
export APPLE_API_ISSUER_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
./scripts/upload_customer_to_testflight.sh
```

דרוש: IPA קיים (הרץ קודם `./scripts/build_customer_for_stores.sh`).

## העלאה ידנית (xcrun altool)

```bash
xcrun altool --upload-app --type ios -f apps/customer_app/build/ios/ipa/customer_app.ipa \
  -u YOUR_APPLE_ID -p @keychain:AC_PASSWORD
```

**הערה:** `AC_PASSWORD` – App-Specific Password ב-Keychain (יצירה ב-[appleid.apple.com](https://appleid.apple.com)).

---

## Compliance (Export / Encryption)

לכל האפליקציות: **Export Compliance** = שימוש רק ב־HTTPS (סטנדרטי), פטור מתיעוד. ב־Info.plist נוסף `ITSAppUsesNonExemptEncryption = false`. פרטים מלאים: [IOS_COMPLIANCE.md](IOS_COMPLIANCE.md).

## אם יצוא IPA נכשל (No signing certificate "iOS Distribution")

אם `flutter build ipa` יוצר Archive אבל נכשל ביצוא IPA בגלל "No Accounts" / "No signing certificate iOS Distribution":

1. **לא צריך לבנות IPA שוב** – השתמש ב-Archive שכבר נוצר.
2. פתח את ה-Archive ב-Xcode:
   ```bash
   open apps/customer_app/build/ios/archive/Runner.xcarchive
   ```
3. ב-Organizer: בחר את ה-Archive → **Distribute App** → **App Store Connect** → **Upload**.
4. Xcode יבקש התחברות Apple ID (אם עדיין לא) ויכול לנהל חתימה אוטומטית – אחרי ההעלאה ה-IPA לא נדרש.

כך אפשר להעלות ל-TestFlight בלי תעודת Distribution מוכנה מראש (Xcode מטפל בחתימה בהעלאה).

---

## אזהרות נוכחיות

- **App Icon / Launch Image:** כרגע מוגדר placeholder. החלף ב-`ios/Runner/Assets.xcassets`.
- **חסר תעודת Distribution:** אם `flutter build ipa` נכשל ביצוא IPA – השתמש ב-Archive והעלה דרך Xcode Organizer (ראה "אם יצוא IPA נכשל" למעלה).
