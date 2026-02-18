# iOS Compliance Information – All Apps

Use this when App Store Connect or Xcode asks for **Export Compliance** and related questions for each app. All four apps (Customer, Partner, Courier, Admin) use the same encryption posture; only usage descriptions differ.

---

## Export Compliance (Encryption)

| Question | Answer for all apps |
|----------|----------------------|
| **Does your app use encryption?** | Yes (HTTPS only). |
| **Is your app exempt from export compliance documentation?** | Yes. The app uses only **standard encryption** (HTTPS/TLS) for: authentication (Supabase Auth), API calls (Supabase, Edge Functions), and in-app data in transit. No proprietary or additional encryption. |
| **ITSAppUsesNonExemptEncryption** | Set to `false` in each app’s `Info.plist` so Apple treats the app as exempt and may skip the prompt. |

In App Store Connect / Xcode when asked:
- **Uses Encryption:** Yes  
- **Exempt:** Yes (standard encryption for HTTPS only; no proprietary cryptography).

---

## Per-app summary

| App | Bundle ID | Encryption | Advertising ID | Location | Notes |
|-----|-----------|------------|----------------|----------|--------|
| **Customer** | com.delivery.customerApp | HTTPS only | No | When In Use, Always (optional) | Restaurants, delivery address, ETA. |
| **Partner** | com.delivery.partnerApp | HTTPS only | No | When In Use (optional) | Menu, orders, no background location. |
| **Courier** | com.delivery.courierApp | HTTPS only | No | When In Use, Always (background) | Delivery tracking; background location for active delivery. |
| **Admin** | com.delivery.adminApp | HTTPS only | No | When In Use (optional) | Dashboard, no background location. |

---

## Advertising Identifier (IDFA)

| Question | Answer for all apps |
|----------|----------------------|
| **Does this app use the Advertising Identifier (IDFA)?** | **No.** The apps do not use IDFA for advertising or attribution. |

If you later add analytics or ads that use IDFA, change to Yes and complete the App Tracking Transparency (ATT) and purpose strings.

---

## Content Rights / Other

- **Content Rights:** You have the right to use all content (text, images, branding) in the app, or it is licensed for this use.
- **Proprietary cryptography:** None; only standard HTTPS/TLS.

---

## Info.plist (already set)

Each app’s `ios/Runner/Info.plist` includes:

```xml
<key>ITSAppUsesNonExemptEncryption</key>
<false/>
```

This declares that the app does **not** use non-exempt (proprietary) encryption, so export compliance is satisfied with standard HTTPS-only use.

---

## Where to set in App Store Connect

After uploading a build:

1. **App Store Connect** → Your App → **TestFlight** or **App Store** tab.
2. Select the build → **Compliance** / **Export Compliance**.
3. Set **Uses Encryption** → Yes, **Exempt** → Yes (standard encryption only).
4. **Advertising Identifier** → No (unless you use IDFA).
5. Save.

Using `ITSAppUsesNonExemptEncryption = false` in Info.plist can reduce or pre-fill these questions on subsequent uploads.
