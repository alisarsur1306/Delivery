/// Common UI strings and translations for the Delivery platform (Israel 2026).
/// Hebrew labels for order statuses and shared text.

/// Returns a user-friendly Hebrew label for an order status.
String orderStatusLabel(String status) {
  switch (status.toUpperCase()) {
    case 'CREATED':
      return 'הזמנה התקבלה';
    case 'CONFIRMED':
      return 'אושר';
    case 'REJECTED':
      return 'נדחה';
    case 'PREPARING':
      return 'בהכנה';
    case 'READY_FOR_PICKUP':
      return 'מוכן לאיסוף';
    case 'OUT_FOR_DELIVERY':
      return 'בדרך אליך';
    case 'DELIVERED':
      return 'הושלמה';
    default:
      return status;
  }
}

/// Auth-related strings.
abstract class AuthStrings {
  static const String signIn = 'התחברות';
  static const String createAccount = 'יצירת חשבון';
  static const String email = 'אימייל';
  static const String password = 'סיסמה';
  static const String fullNameOptional = 'שם מלא (אופציונלי)';
  static const String referralCodeOptional = 'קוד הפניה (אופציונלי)';
  static const String signInButton = 'התחבר';
  static const String signUpButton = 'הירשם';
  static const String alreadyHaveAccount = 'יש חשבון? התחבר';
  static const String createAccountCta = 'יצירת חשבון';
  static const String somethingWentWrong = 'משהו השתבש, נסה שוב';
  static const String adminOnly = 'גישה למנהלים בלבד';
}

/// Partner app strings.
abstract class PartnerStrings {
  static const String orders = 'הזמנות';
  static const String menuEditor = 'עורך תפריט';
  static const String openClosed = 'פתוח / סגור';
  static const String accept = 'אישור';
  static const String reject = 'דחייה';
  static const String preparing = 'בהכנה';
  static const String ready = 'מוכן';
  static const String ordersKds = 'הזמנות (KDS)';
}

/// Courier app strings.
abstract class CourierStrings {
  static const String availableDeliveries = 'משלוחים פנויים';
  static const String take = 'אקח';
  static const String address = 'כתובת:';
  static const String activeDelivery = 'המשלוח הפעיל';
  static const String pickedUpOnTheWay = 'אספתי - בדרך';
  static const String delivered = 'הושלמה';
}

/// Admin app strings.
abstract class AdminStrings {
  static const String users = 'משתמשים';
  static const String allDeliveries = 'כל המשלוחים';
  static const String disputes = 'תלונות';
  static const String status = 'סטטוס';
  static const String all = 'הכל';
}

/// Returns Hebrew label for dispute status.
String disputeStatusLabel(String status) {
  switch (status.toLowerCase()) {
    case 'open':
      return 'פתוח';
    case 'resolved':
      return 'טופל';
    default:
      return status;
  }
}

/// Partner settings and menu strings.
abstract class PartnerSettingsStrings {
  static const String thermalPrinter = 'מדפסת תרמית';
  static const String ipAddress = 'כתובת IP';
  static const String portDefault = 'פורט (ברירת מחדל 9100)';
  static const String cancel = 'ביטול';
  static const String save = 'שמור';
  static const String printerSaved = 'המדפסת נשמרה';
  static const String settings = 'הגדרות';
  static const String createRestaurantPrompt = 'צור את המסעדה שלך כדי להתחיל';
  static const String createRestaurant = 'צור מסעדה';
  static const String open = 'פתוח';
  static const String closed = 'סגור';
  static const String storeAvailability = 'זמינות החנות';
  static const String networkPrinterIp = 'כתובת IP למדפסת קבלות';
  static const String menu = 'תפריט';
  static const String createRestaurantFirst = 'צור מסעדה בהגדרות קודם';
  static const String addCategory = 'הוסף קטגוריה';
  static const String newCategory = 'קטגוריה חדשה';
  static const String name = 'שם';
  static const String add = 'הוסף';
  static const String newItem = 'מנה חדשה';
  static const String price = 'מחיר';
  static const String restaurant = 'מסעדה';
  static const String printed = 'הודפס';
  static const String printFailed = 'ההדפסה נכשלה. בדוק את המדפסת בהגדרות.';
}

/// Cart / promo strings.
abstract class CartStrings {
  static const String invalidCode = 'קוד לא תקין';
  static const String validateFailed = 'אימות הנחה נכשל';
}

/// Receipt / thermal printer strings.
abstract class ReceiptStrings {
  static const String orderLabel = 'הזמנה #';
  static const String delivery = 'משלוח:';
  static const String notes = 'הערות:';
  static const String item = 'מנה';
  static const String total = 'סה"כ:';
}

/// Maps raw Supabase AuthException messages to friendly Hebrew.
String authErrorMessage(String? raw) {
  if (raw == null || raw.isEmpty) return AuthStrings.somethingWentWrong;
  final lower = raw.toLowerCase();
  if (lower.contains('invalid login') ||
      lower.contains('invalid credentials')) {
    return 'אימייל או סיסמה שגויים';
  }
  if (lower.contains('email not confirmed')) {
    return 'יש לאמת את האימייל לפני ההתחברות';
  }
  if (lower.contains('user already registered') ||
      lower.contains('already registered')) {
    return 'משתמש כבר קיים עם אימייל זה';
  }
  if (lower.contains('password')) {
    return 'הסיסמה חייבת להכיל לפחות 6 תווים';
  }
  return raw;
}
