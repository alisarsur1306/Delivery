// Basic Flutter widget test.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:customer_app/main.dart';

void main() {
  testWidgets('App builds without error', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await DeliverySupabase.init(
      url: 'https://test.supabase.co',
      anonKey: 'test-key',
    );
    await tester.pumpWidget(const ProviderScope(child: CustomerApp()));
    await tester.pump();
  });
}
