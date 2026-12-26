import 'package:consart_entregas/access_page.dart';
import 'package:consart_entregas/access_service.dart';
import 'package:consart_entregas/api_service.dart';
import 'package:consart_entregas/login_page.dart';
import 'package:consart_entregas/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ApiService.instance.load();
    await AccessService.instance.load();
  });

  test('key format', () {
    final ok = 'app_00000000000191_${'a' * 40}';
    expect(AccessService.keyPattern.hasMatch(ok), isTrue);
    expect(AccessService.keyPattern.hasMatch('pdv_00000000000191_${'a' * 40}'), isFalse);
    expect(AccessService.keyPattern.hasMatch('app_123_abc'), isFalse);
  });

  test('malformed key is refused before calling the Consart API', () async {
    expect(() => AccessService.instance.configure('nonsense'),
        throwsA(isA<ApiException>()));
    expect(AccessService.instance.hasKey, isFalse);
  });

  test('changing the ERP address logs out', () async {
    final api = ApiService.instance;
    api.token = 'abc';
    await api.setServer('erp.consart.com.br/sodiminas');
    expect(api.serverUrl, 'https://erp.consart.com.br/sodiminas');
    expect(api.isLoggedIn, isFalse);
  });

  testWidgets('login has no server field and a settings button', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginPage()));
    expect(find.text('Servidor'), findsNothing);
    expect(find.byTooltip('Configurar acesso'), findsOneWidget);
    await tester.tap(find.byTooltip('Configurar acesso'));
    await tester.pumpAndSettle();
    expect(find.byType(AccessPage), findsOneWidget);
    expect(find.text('Conectar'), findsOneWidget);
    expect(find.text('Ler QR Code'), findsOneWidget);
  });

  test('entregas releases: routes and route building separately', () async {
    final a = AccessService.instance;
    expect(a.released, isTrue);
    a.key = 'app_00000000000191_${'a' * 40}';
    a.apps = {
      'entregas': {
        'enabled': true,
        'modules': {'rotas': true, 'montar_rota': false},
      },
    };
    expect(a.released, isTrue);
    expect(a.allows('rotas'), isTrue);
    expect(a.allows('montar_rota'), isFalse);
    a.apps = {
      'entregas': {
        'enabled': false,
        'modules': {'rotas': true, 'montar_rota': true},
      },
    };
    expect(a.released, isFalse);
    // Consart panel that does not know Entregas yet: app stays released.
    a.apps = {'produtos': {'enabled': true}};
    expect(a.released, isTrue);
    a.key = null;
    a.apps = null;
  });

  testWidgets('without a key the app opens on the key screen only',
      (tester) async {
    // Even an old install that still has an ERP session must not open.
    ApiService.instance.token = 'abc';
    await tester.pumpWidget(const EntregasApp());
    expect(find.byType(AccessPage), findsOneWidget);
    expect(find.byType(LoginPage), findsNothing);
    expect(find.byType(BackButton), findsNothing);
    expect(find.text('Sem chave: informar o endereço do ERP'), findsNothing);
    expect(find.text('Sem chave configurada'), findsNothing);
    expect(find.textContaining('https://'), findsNothing);
    ApiService.instance.token = null;
  });

  testWidgets('removing or losing the key goes back to the key screen',
      (tester) async {
    AccessService.instance.key = 'app_00000000000191_${'a' * 40}';
    await tester.pumpWidget(const EntregasApp());
    expect(find.byType(LoginPage), findsOneWidget);
    await AccessService.instance.clear();
    await tester.pumpAndSettle();
    expect(find.byType(AccessPage), findsOneWidget);
    expect(find.byType(LoginPage), findsNothing);
  });
}
