import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kruhub_mobile/main.dart';
import 'package:kruhub_mobile/services/api_service.dart';
import 'package:kruhub_mobile/widgets/user_greeting_header.dart';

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

  testWidgets('greeting header handles a long name on a narrow screen', (
    WidgetTester tester,
  ) async {
    final previousProfile = ApiService.currentUserProfile;
    ApiService.currentUserProfile = {
      'name': 'Timothy Albert Pratama with a long account name',
    };
    tester.view.physicalSize = const Size(320, 240);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      ApiService.currentUserProfile = previousProfile;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: UserGreetingHeader(),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Hello, Timothy'), findsOneWidget);
  });
}
