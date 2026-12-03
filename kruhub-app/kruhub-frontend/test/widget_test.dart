import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kruhub_mobile/main.dart';
import 'package:kruhub_mobile/services/api_service.dart';

void main() {
  testWidgets('KruHub app loads login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const KruHubApp());

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
  });

  test('Android emulator uses the local backend host', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    expect(ApiService.baseUrl, 'http://10.0.2.2:8000/api');
  });
}
