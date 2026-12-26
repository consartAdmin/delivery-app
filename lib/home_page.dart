import 'package:flutter/material.dart';

import 'access_page.dart';
import 'access_service.dart';
import 'api_service.dart';
import 'login_page.dart';
import 'not_released_page.dart';
import 'pending_page.dart';
import 'receipts_page.dart';
import 'trips_page.dart';

/// Início: mostra o app só se a Consart liberou o Entregas para a empresa.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AccessService.instance,
      builder: (context, _) => AccessService.instance.released
          ? const _Home()
          : const NotReleasedPage(),
    );
  }
}

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _Tab {
  final String title;
  final Widget page;
  final NavigationDestination destination;
  const _Tab(this.title, this.page, this.destination);
}

class _HomeState extends State<_Home> {
  int _tab = 0;

  Future<void> _logout() async {
    await ApiService.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  Future<void> _menu(String v) async {
    if (v == 'logout') return _logout();
    if (v == 'access') {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const AccessPage()));
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = AccessService.instance;
    final tabs = <_Tab>[
      // Quem monta rotas também precisa ver as rotas para abrir e seguir.
      if (access.allows('rotas') || access.allows('montar_rota'))
        const _Tab(
            'Entregas',
            TripsPage(),
            NavigationDestination(
                icon: Icon(Icons.route_outlined),
                selectedIcon: Icon(Icons.route),
                label: 'Rotas')),
      if (access.allows('montar_rota'))
        const _Tab(
            'Pendentes',
            PendingPage(),
            NavigationDestination(
                icon: Icon(Icons.inventory_2_outlined),
                selectedIcon: Icon(Icons.inventory_2),
                label: 'Pendentes')),
      if (access.allows('rotas'))
        const _Tab(
            'Canhotos',
            ReceiptsPage(),
            NavigationDestination(
                icon: Icon(Icons.draw_outlined),
                selectedIcon: Icon(Icons.draw),
                label: 'Canhotos')),
    ];
    final index = _tab < tabs.length ? _tab : 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(tabs[index].title),
        actions: [
          PopupMenuButton<String>(
            onSelected: _menu,
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text([
                  ApiService.instance.userName ?? '',
                  if (access.companyName?.isNotEmpty == true) access.companyName!,
                ].join(' · ')),
              ),
              const PopupMenuItem(
                  value: 'access', child: Text('Configurar acesso')),
              const PopupMenuItem(value: 'logout', child: Text('Sair')),
            ],
          ),
        ],
      ),
      body: IndexedStack(
          index: index, children: [for (final t in tabs) t.page]),
      bottomNavigationBar: tabs.length < 2
          ? null
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [for (final t in tabs) t.destination],
            ),
    );
  }
}
