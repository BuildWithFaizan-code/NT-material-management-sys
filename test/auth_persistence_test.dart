import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:newtechmms/config/api_config.dart';
import 'package:newtechmms/pages/login_page.dart';
import 'package:newtechmms/services/token_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LoginPage Autofill & Remember Me UI Tests', () {
    testWidgets('Login form is wrapped in AutofillGroup with expected autofillHints and Remember me checkbox',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: LoginPage(),
        ),
      );

      final autofillGroupFinder = find.byType(AutofillGroup);
      expect(autofillGroupFinder, findsOneWidget);
      final autofillGroup = tester.widget<AutofillGroup>(autofillGroupFinder);
      expect(autofillGroup.onDisposeAction, AutofillContextAction.commit);

      // Verify username and password fields carry proper autofill hints
      final editableTexts = tester.widgetList<EditableText>(find.byType(EditableText)).toList();
      expect(editableTexts.length, greaterThanOrEqualTo(2));

      final usernameEditable = editableTexts[0];
      final passwordEditable = editableTexts[1];

      expect(usernameEditable.autofillHints, containsAll([AutofillHints.username, AutofillHints.email]));
      expect(usernameEditable.keyboardType, TextInputType.emailAddress);
      expect(passwordEditable.autofillHints, contains(AutofillHints.password));
      expect(passwordEditable.obscureText, isTrue);

      // Verify Remember me defaults to true and toggles on tap
      final checkboxFinder = find.byType(Checkbox);
      expect(checkboxFinder, findsOneWidget);
      expect(tester.widget<Checkbox>(checkboxFinder).value, isTrue);

      await tester.ensureVisible(checkboxFinder);
      await tester.pump();
      await tester.tap(checkboxFinder);
      await tester.pump();
      expect(tester.widget<Checkbox>(checkboxFinder).value, isFalse);
    });
  });

  group('TokenStorageService persist flag Tests', () {
    const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    final Map<String, String> mockSecureStore = {};

    setUp(() {
      mockSecureStore.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
        final key = args['key'] as String?;
        switch (call.method) {
          case 'write':
            if (key != null) {
              mockSecureStore[key] = args['value'] as String? ?? '';
            }
            return null;
          case 'read':
            return key != null ? mockSecureStore[key] : null;
          case 'delete':
            if (key != null) {
              mockSecureStore.remove(key);
            }
            return null;
          default:
            return null;
        }
      });
    });

    tearDown(() async {
      await TokenStorageService.instance.clearTokens();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('saveTokens with persist=true writes to both memory and secure storage', () async {
      await TokenStorageService.instance.saveTokens(
        accessToken: 'access-123',
        refreshToken: 'refresh-123',
        persist: true,
      );

      expect(await TokenStorageService.instance.getAccessToken(), 'access-123');
      expect(await TokenStorageService.instance.getRefreshToken(), 'refresh-123');
      expect(mockSecureStore['nt_mms_access_token'], 'access-123');
      expect(mockSecureStore['nt_mms_refresh_token'], 'refresh-123');
    });

    test('saveTokens with persist=false keeps in-memory tokens and deletes persistent storage', () async {
      // Seed prior persisted tokens
      await TokenStorageService.instance.saveTokens(
        accessToken: 'old-access',
        refreshToken: 'old-refresh',
        persist: true,
      );
      expect(mockSecureStore['nt_mms_refresh_token'], 'old-refresh');

      // Session-only login should keep new tokens in memory but clear disk storage
      await TokenStorageService.instance.saveTokens(
        accessToken: 'session-access',
        refreshToken: 'session-refresh',
        persist: false,
      );

      expect(await TokenStorageService.instance.getAccessToken(), 'session-access');
      expect(await TokenStorageService.instance.getRefreshToken(), 'session-refresh');
      expect(mockSecureStore.containsKey('nt_mms_access_token'), isFalse);
      expect(mockSecureStore.containsKey('nt_mms_refresh_token'), isFalse);
    });
  });

  group('ApiConfig Tests', () {
    test('baseUrl resolves cleanly for non-release test environment', () {
      expect(ApiConfig.baseUrl, isNotEmpty);
      // Verify prodUrl uses either /api (web) or Render HTTPS URL (native)
      expect(
        ApiConfig.prodUrl == '/api' ||
            ApiConfig.prodUrl == 'https://nt-material-management-sys-api.onrender.com/api',
        isTrue,
      );
      expect(jsonEncode({'ok': true}), isNotEmpty);
    });
  });
}
