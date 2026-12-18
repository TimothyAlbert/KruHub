import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kruhub_mobile/main.dart';
import 'package:kruhub_mobile/services/app_language.dart';
import 'package:kruhub_mobile/services/api_service.dart';
import 'package:kruhub_mobile/widgets/project_selector_header.dart';
import 'package:kruhub_mobile/widgets/user_greeting_header.dart';

void main() {
  testWidgets('KruHub app loads login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const KruHubApp());

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.byKey(const ValueKey('kruhub-logo')), findsOneWidget);
  });

  testWidgets('app applies the selected Indonesian locale', (
    WidgetTester tester,
  ) async {
    AppLanguage.setLanguage('id');
    addTearDown(() => AppLanguage.setLanguage('en'));

    await tester.pumpWidget(const KruHubApp());

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.locale, const Locale('id'));
  });

  test('Android emulator uses the local backend host', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    expect(ApiService.baseUrl, 'http://10.0.2.2:8000/api');
  });

  test('API base URL always has exactly one api prefix', () {
    expect(
      ApiService.normalizeApiBaseUrl(
        'https://merchant-lindsay-accepted-recipe.trycloudflare.com/',
      ),
      'https://merchant-lindsay-accepted-recipe.trycloudflare.com/api',
    );
    expect(
      ApiService.normalizeApiBaseUrl(
        'https://merchant-lindsay-accepted-recipe.trycloudflare.com/api/',
      ),
      'https://merchant-lindsay-accepted-recipe.trycloudflare.com/api',
    );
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

  testWidgets(
    'project selector handles a long project name on narrow screens',
    (WidgetTester tester) async {
      const projectName =
          'A very long project name that should not overflow the header';
      final project = {'id': 1, 'name': projectName, 'team_code': ''};
      tester.view.physicalSize = const Size(320, 240);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ProjectSelectorHeader(
                userProjects: [project],
                activeProject: project,
                onProjectSelected: (_) {},
                onRefresh: () {},
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text(projectName), findsOneWidget);
    },
  );
}
