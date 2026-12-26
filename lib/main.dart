import 'dart:async';

import 'package:flutter/material.dart';

import 'access_page.dart';
import 'access_service.dart';
import 'api_service.dart';
import 'home_page.dart';
import 'login_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiService.instance.load();
  await AccessService.instance.load();
  // Confere a chave na Consart sem segurar a abertura. Chave revogada: volta
  // para a tela da chave.
  unawaited(AccessService.instance.recheck());
  runApp(const EntregasApp());
}

/// Sem chave de aplicativo válida o Entregas não abre: fica na tela da chave.
/// Se a chave for removida ou revogada (conferência na abertura), volta para ela.
class EntregasApp extends StatefulWidget {
  const EntregasApp({super.key});

  /// Primeira tela: chave → login → início.
  static Widget startPage() {
    if (!AccessService.instance.hasKey) return const AccessPage(required: true);
    return ApiService.instance.isLoggedIn ? const HomePage() : const LoginPage();
  }

  @override
  State<EntregasApp> createState() => _EntregasAppState();
}

class _EntregasAppState extends State<EntregasApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late bool _hadKey;

  @override
  void initState() {
    super.initState();
    _hadKey = AccessService.instance.hasKey;
    AccessService.instance.addListener(_onAccess);
  }

  @override
  void dispose() {
    AccessService.instance.removeListener(_onAccess);
    super.dispose();
  }

  void _onAccess() {
    final hasKey = AccessService.instance.hasKey;
    if (_hadKey && !hasKey) {
      _navigator.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AccessPage(required: true)),
        (_) => false,
      );
    }
    _hadKey = hasKey;
  }

  ThemeData _theme(Brightness b) => ThemeData(
        colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF089FD2), brightness: b),
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          isDense: true,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigator,
      title: 'CONSART Entregas',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: EntregasApp.startPage(),
    );
  }
}
