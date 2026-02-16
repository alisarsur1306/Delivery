import 'package:fpdart/fpdart.dart';

/// Result of validating a payment-related amount (e.g. order total, discount).
///
/// All functions that handle payment or financial data must be documented
/// and use [Either] for error handling where appropriate.
class PaymentAmountResult {
  const PaymentAmountResult(this.amount);
  final double amount;
}

/// Parses a string as a non-negative payment amount.
///
/// Returns [Left] with an error message if the input is invalid or negative;
/// [Right] with [PaymentAmountResult] if valid. Use for any user input
/// that will be used in order/payment flows.
Either<String, PaymentAmountResult> parsePaymentAmount(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return Either.left('Amount is required');
  final value = double.tryParse(trimmed);
  if (value == null) return Either.left('Invalid amount');
  if (value < 0) return Either.left('Amount cannot be negative');
  return Either.right(PaymentAmountResult(value));
}
