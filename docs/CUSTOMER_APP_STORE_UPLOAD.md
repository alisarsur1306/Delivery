# העלאת אפליקציית לקוח לחנות (App Store + Google Play)

מדריך להעלאת **אפליקציית הלקוח** (customer_app) ל-App Store (iOS) ול-Google Play (Android).

---

## 1. דרישות מוקדמות

- **Supabase:** `SUPABASE_URL` ו־`SUPABASE_ANON_KEY` (מהדשבורד או מ־`backend/.env`).
- **iOS:** חשבון Apple Developer, Xcode, תעודת Distribution, Provisioning Profile ל־`com.delivery.customerApp` (או ה-Bundle ID שבפרויקט).
- **Android:** חשבון Google Play Developer, keystore לחתימת release (או השאר חתימת debug לבדיקות פנימיות). אם בניית AAB נכשלת עם `LicenceNotAcceptedException` – הרץ `sdkmanager --licenses` (או Android Studio → SDK Manager → SDK Tools → סמן רישיונות) ואז הרץ שוב את הסקריפט.

---

## 2. בניית הקבצים להעלאה

### טעינת משתני סביבה

```bash
# מהשורש של הפרויקט – טעינה מ-backend/.env (אם קיים)
export SUPABASE_URL=https://YOUR_PROJECT.supabase.co
export SUPABASE_ANON_KEY=your_anon_key
# אם יש backend/.env עם SUPABASE_* – הסקריפט טוען אוטומטית
```

### בנייה (סקריפט אחד – iOS + Android)

```bash
./scripts/build_customer_for_stores.sh
```

אחרי ההרצה:
- **iOS:** `apps/customer_app/build/ios/ipa/*.ipa` (להעלאה ל-App Store Connect / TestFlight).
- **Android:** `apps/customer_app/build/app/outputs/bundle/release/app-release.aab` (להעלאה ל-Google Play Console).

### בנייה ידנית

```bash
DART_DEFINES="--dart-define=SUPABASE_URL=$SUPABASE_URL --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY"

cd apps/customer_app

# iOS (IPA ל-TestFlight / App Store)
flutter build ipa $DART_DEFINES

# Android (App Bundle ל-Google Play)
flutter build appbundle $DART_DEFINES
```

---

## 3. העלאה ל-App Store (iOS)

1. **צור אפליקציה ב-App Store Connect** (אם עדיין לא):
   - [App Store Connect](https://appstoreconnect.apple.com) → My Apps → **+** → New App.
   - Bundle ID: `com.delivery.customerApp` (או כפי שמוגדר ב־`ios/Runner.xcodeproj`).
   - שם: Delivery לקוח (או לפי בחירתך).

2. **העלאת ה-IPA:**
   - **אפשרות א' – Xcode:**  
     `open apps/customer_app/build/ios/archive/Runner.xcarchive`  
     → Organizer → Distribute App → App Store Connect → Upload.
   - **אפשרות ב' – שורת פקודה:**  
     `xcrun altool --upload-app -f apps/customer_app/build/ios/ipa/*.ipa -t ios -u YOUR_APPLE_ID -p @keychain:AC_PASSWORD`  
     (App-Specific Password ב-[appleid.apple.com](https://appleid.apple.com)).

3. ב-App Store Connect: בחר build → שלח לבדיקה → אחרי אישור – "Submit for Review" לפרסום בחנות.

---

## 4. העלאה ל-Google Play (Android)

1. **צור אפליקציה ב-Play Console** (אם עדיין לא):
   - [Google Play Console](https://play.google.com/console) → Create app.
   - Application ID בדרך כלל: `com.delivery.customer_app` (מ־`android/app/build.gradle.kts`).

2. **חתימת Release:**  
   כרגע הפרויקט מוגדר עם חתימת debug ל-release. לייצור:
   - צור keystore והגדר `android/app/build.gradle.kts` עם `signingConfigs.release` (keyStore, keyAlias, passwords).
   - או השתמש ב-[Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756) – Google ינהל את מפתח החתימה; אתה מעלה AAB חתום ב-upload key.

3. **העלאת AAB:**
   - Play Console → האפליקציה → Release → Production (או Testing) → Create new release.
   - העלה את הקובץ: `apps/customer_app/build/app/outputs/bundle/release/app-release.aab`.
   - מלא פרטי release, שמור ופרסם (או "Review release" לבדיקה).

---

## 5. סיכום

| פלטפורמה | קובץ להעלאה | לאן |
|----------|-------------|-----|
| iOS | `apps/customer_app/build/ios/ipa/*.ipa` | App Store Connect → TestFlight / App Store |
| Android | `apps/customer_app/build/app/outputs/bundle/release/app-release.aab` | Google Play Console → Release |

העלאה בפועל מתבצעת בחשבונות Apple ו-Google שלך; הסקריפט והמדריך מכינים רק את קבצי הבנייה עם ה-dart-defines הנכונים.
