import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final _t = globalTranslationService;

class RateOrderScreen extends ConsumerStatefulWidget {
  final String orderId;
  const RateOrderScreen({super.key, required this.orderId});

  @override
  ConsumerState<RateOrderScreen> createState() => _RateOrderScreenState();
}

class _RateOrderScreenState extends ConsumerState<RateOrderScreen> {
  double _rating = 0;
  final _commentController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_rating == 0) return;
    setState(() => _submitting = true);
    try {
      // Fetch order to get restaurant_id
      final order = await DeliverySupabase.client
          .from('orders')
          .select('restaurant_id')
          .eq('id', widget.orderId)
          .maybeSingle();
      if (order == null) throw Exception('Order not found');
      final restaurantId = order['restaurant_id'] as String;
      final uid = currentUserId;
      if (uid == null) return;

      await DeliverySupabase.client.from('order_reviews').insert({
        'order_id': widget.orderId,
        'customer_id': uid,
        'restaurant_id': restaurantId,
        'rating': _rating.round(),
        'comment': _commentController.text.trim().isEmpty
            ? null
            : _commentController.text.trim(),
      });

      if (mounted) {
        showCustomSnackBar(
          context,
          message: _t.tr('customer.rating.thankYou'),
          variant: SnackBarVariant.success,
          duration: const Duration(seconds: 2),
        );
        context.pop();
      }
    } catch (e) {
      debugPrint('Rating error: $e');
      if (mounted) {
        setState(() => _submitting = false);
        showCustomSnackBar(
          context,
          message: _t.tr('customer.rating.ratingError'),
          variant: SnackBarVariant.error,
          duration: const Duration(seconds: 3),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(_t.tr('customer.rating.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(DesignTokens.spacingLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _t.tr('customer.rating.howWasOrder'),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: DesignTokens.spacingLg),
            Center(
              child: RatingStars(
                rating: _rating,
                size: 40,
                interactive: true,
                onRatingChanged: (v) => setState(() => _rating = v),
                semanticLabel: _t.tr('customer.rating.selectRating'),
              ),
            ),
            const SizedBox(height: DesignTokens.spacingSm),
            Center(
              child: Text(
                _rating == 0
                    ? _t.tr('customer.rating.tapStars')
                    : _t.tr('customer.rating.outOf5', args: {'rating': '${_rating.round()}'}),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
            const SizedBox(height: DesignTokens.spacingLg),
            TextField(
              controller: _commentController,
              decoration: InputDecoration(
                labelText: _t.tr('customer.rating.commentOptional'),
                border: const OutlineInputBorder(),
                hintText: _t.tr('customer.rating.tellMore'),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: DesignTokens.spacingLg),
            FilledButton(
              onPressed: _rating > 0 && !_submitting ? _submit : null,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: _submitting
                  ? const SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_t.tr('customer.rating.submitRating')),
            ),
          ],
        ),
      ),
    );
  }
}
