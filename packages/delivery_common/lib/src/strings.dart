/// Common UI strings and translations for the Delivery platform.
/// Dynamic getters backed by [TranslationService] — supports i18n.
import 'translation_service.dart';

/// Global translation service instance. Set via [setGlobalTranslationService]
/// during app initialization.
TranslationService _t = TranslationService.fallback();

/// Sets the global [TranslationService] used by all string getters.
/// Call from main() after [TranslationService.init].
void setGlobalTranslationService(TranslationService svc) {
  _t = svc;
}

/// Returns the active global [TranslationService].
TranslationService get globalTranslationService => _t;

/// Returns a user-friendly label for an order status.
String orderStatusLabel(String status) {
  return _t.tr('status.${status.toLowerCase()}');
}

/// Day-of-week labels (index 0=Sunday .. 6=Saturday).
List<String> get dayLabels => List.generate(7, (i) => _t.tr('days.$i'));

/// Auth-related strings.
abstract class AuthStrings {
  static String get signIn => _t.tr('auth.signIn');
  static String get createAccount => _t.tr('auth.createAccount');
  static String get email => _t.tr('auth.email');
  static String get password => _t.tr('auth.password');
  static String get fullNameOptional => _t.tr('auth.fullNameOptional');
  static String get referralCodeOptional => _t.tr('auth.referralCodeOptional');
  static String get signInButton => _t.tr('auth.signInButton');
  static String get signUpButton => _t.tr('auth.signUpButton');
  static String get alreadyHaveAccount => _t.tr('auth.alreadyHaveAccount');
  static String get createAccountCta => _t.tr('auth.createAccountCta');
  static String get somethingWentWrong => _t.tr('auth.somethingWentWrong');
  static String get adminOnly => _t.tr('auth.adminOnly');
  static String get forgotPassword => _t.tr('auth.forgotPassword');
  static String get resetPasswordSent => _t.tr('auth.resetPasswordSent');
  static String get resetPasswordError => _t.tr('auth.resetPasswordError');
  static String get emailInvalid => _t.tr('auth.emailInvalid');
}

/// Partner app strings.
abstract class PartnerStrings {
  static String get orders => _t.tr('partner.orders');
  static String get menuEditor => _t.tr('partner.menuEditor');
  static String get openClosed => _t.tr('partner.openClosed');
  static String get accept => _t.tr('partner.accept');
  static String get reject => _t.tr('partner.reject');
  static String get preparing => _t.tr('partner.preparing');
  static String get ready => _t.tr('partner.ready');
  static String get ordersKds => _t.tr('partner.ordersKds');
}

/// Courier app strings.
abstract class CourierStrings {
  static String get availableDeliveries =>
      _t.tr('courier.availableDeliveries');
  static String get take => _t.tr('courier.take');
  static String get address => _t.tr('courier.address');
  static String get activeDelivery => _t.tr('courier.activeDelivery');
  static String get pickedUpOnTheWay => _t.tr('courier.pickedUpOnTheWay');
  static String get delivered => _t.tr('courier.delivered');
}

/// Admin app strings.
abstract class AdminStrings {
  static String get users => _t.tr('admin.users');
  static String get allDeliveries => _t.tr('admin.allDeliveries');
  static String get disputes => _t.tr('admin.disputes');
  static String get status => _t.tr('admin.status');
  static String get all => _t.tr('admin.all');
  // Form labels
  static String get restaurantName => _t.tr('admin.restaurantName');
  static String get address => _t.tr('admin.address');
  static String get prepTime => _t.tr('admin.prepTime');
  static String get deliveryRadius => _t.tr('admin.deliveryRadius');
  static String get usageLimit => _t.tr('admin.usageLimit');
  static String get fullName => _t.tr('admin.fullName');
  static String get role => _t.tr('admin.role');
  static String get searchPlaceholder => _t.tr('admin.searchPlaceholder');
  static String get fromDate => _t.tr('admin.fromDate');
  static String get toDate => _t.tr('admin.toDate');
  static String get minTotal => _t.tr('admin.minTotal');
  static String get maxTotal => _t.tr('admin.maxTotal');
  static String get unassign => _t.tr('admin.unassign');
  static String get edit => _t.tr('admin.edit');
  static String get online => _t.tr('admin.online');
  static String get offline => _t.tr('admin.offline');
  static String get clearFilters => _t.tr('admin.clearFilters');
  static String get noExpiration => _t.tr('admin.noExpiration');
  static String get saveError => _t.tr('admin.saveError');
  static String get selectAll => _t.tr('admin.selectAll');
  static String get deselectAll => _t.tr('admin.deselectAll');
  static String get paymentMethod => _t.tr('admin.paymentMethod');
  static String get editRestaurant => _t.tr('admin.editRestaurant');
  static String get addRestaurant => _t.tr('admin.addRestaurant');
  static String get editUser => _t.tr('admin.editUser');
  static String get resolveDispute => _t.tr('admin.resolveDispute');
  static String get resolveSuccess => _t.tr('admin.resolveSuccess');
  static String get resolveError => _t.tr('admin.resolveError');
  static String get confirmResolve => _t.tr('admin.confirmResolve');
  static String get assignCourier => _t.tr('admin.assignCourier');
  static String get confirmUnassign => _t.tr('admin.confirmUnassign');
}

/// Returns Hebrew label for dispute status.
String disputeStatusLabel(String status) {
  return _t.tr('disputeStatus.${status.toLowerCase()}');
}

/// Partner settings and menu strings.
abstract class PartnerSettingsStrings {
  static String get thermalPrinter => _t.tr('partnerSettings.thermalPrinter');
  static String get ipAddress => _t.tr('partnerSettings.ipAddress');
  static String get portDefault => _t.tr('partnerSettings.portDefault');
  static String get cancel => _t.tr('partnerSettings.cancel');
  static String get save => _t.tr('partnerSettings.save');
  static String get printerSaved => _t.tr('partnerSettings.printerSaved');
  static String get settings => _t.tr('partnerSettings.settings');
  static String get createRestaurantPrompt =>
      _t.tr('partnerSettings.createRestaurantPrompt');
  static String get createRestaurant =>
      _t.tr('partnerSettings.createRestaurant');
  static String get open => _t.tr('partnerSettings.open');
  static String get closed => _t.tr('partnerSettings.closed');
  static String get storeAvailability =>
      _t.tr('partnerSettings.storeAvailability');
  static String get networkPrinterIp =>
      _t.tr('partnerSettings.networkPrinterIp');
  static String get menu => _t.tr('partnerSettings.menu');
  static String get createRestaurantFirst =>
      _t.tr('partnerSettings.createRestaurantFirst');
  static String get addCategory => _t.tr('partnerSettings.addCategory');
  static String get newCategory => _t.tr('partnerSettings.newCategory');
  static String get name => _t.tr('partnerSettings.name');
  static String get add => _t.tr('partnerSettings.add');
  static String get newItem => _t.tr('partnerSettings.newItem');
  static String get price => _t.tr('partnerSettings.price');
  static String get restaurant => _t.tr('partnerSettings.restaurant');
  static String get printed => _t.tr('partnerSettings.printed');
  static String get printFailed => _t.tr('partnerSettings.printFailed');
}

/// Cart / promo strings.
abstract class CartStrings {
  static String get invalidCode => _t.tr('cart.invalidCode');
  static String get validateFailed => _t.tr('cart.validateFailed');
}

/// Payment-related strings.
abstract class PaymentStrings {
  static String get declined => _t.tr('payment.declined');
  static String get cardExpired => _t.tr('payment.cardExpired');
  static String get accepted => _t.tr('payment.accepted');
  static String get processingError => _t.tr('payment.processingError');
}

/// Promo code strings.
abstract class PromoStrings {
  static String get invalidCode => _t.tr('promo.invalidCode');
  static String get expired => _t.tr('promo.expired');
  static String get applied => _t.tr('promo.applied');
  static String get alreadyUsed => _t.tr('promo.alreadyUsed');
  static String get limitReached => _t.tr('promo.limitReached');
}

/// Delivery progress strings (courier / customer tracking).
abstract class DeliveryProgressStrings {
  static String get courierHeadingToRestaurant =>
      _t.tr('deliveryProgress.courierHeadingToRestaurant');
  static String get courierAtRestaurant =>
      _t.tr('deliveryProgress.courierAtRestaurant');
  static String get courierPickedUp =>
      _t.tr('deliveryProgress.courierPickedUp');
  static String get courierOnTheWay =>
      _t.tr('deliveryProgress.courierOnTheWay');
  static String get orderDelivered =>
      _t.tr('deliveryProgress.orderDelivered');
  static String get claimedByOther =>
      _t.tr('deliveryProgress.claimedByOther');
}

/// Standardized error strings for consistent UX across apps.
abstract class ErrorStrings {
  static String get networkError => _t.tr('error.networkError');
  static String get generalError => _t.tr('error.generalError');
  static String get serverError => _t.tr('error.serverError');
  static String get timeout => _t.tr('error.timeout');
  static String get unauthorized => _t.tr('error.unauthorized');
  static String loadError(String what) =>
      _t.tr('error.loadError', args: {'what': what});
}

/// Receipt / thermal printer strings.
abstract class ReceiptStrings {
  static String get orderLabel => _t.tr('receipt.orderLabel');
  static String get delivery => _t.tr('receipt.delivery');
  static String get notes => _t.tr('receipt.notes');
  static String get item => _t.tr('receipt.item');
  static String get total => _t.tr('receipt.total');
  static String get customer => _t.tr('receipt.customer');
}

/// Maps raw Supabase AuthException messages to friendly localized text.
String authErrorMessage(String? raw) {
  if (raw == null || raw.isEmpty) {
    return AuthStrings.somethingWentWrong;
  }
  final lower = raw.toLowerCase();
  if (lower.contains('invalid login') ||
      lower.contains('invalid credentials')) {
    return _t.tr('auth.errorInvalidCredentials');
  }
  if (lower.contains('email not confirmed')) {
    return _t.tr('auth.errorEmailNotConfirmed');
  }
  if (lower.contains('user already registered') ||
      lower.contains('already registered')) {
    return _t.tr('auth.errorAlreadyRegistered');
  }
  if (lower.contains('password')) {
    return _t.tr('auth.errorPasswordTooShort');
  }
  return raw;
}
