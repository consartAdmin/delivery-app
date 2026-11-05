import 'package:flutter/material.dart';

import 'api_service.dart';
import 'login_page.dart';
import 'pending_page.dart';
import 'receipts_page.dart';
import 'trips_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;

  Future<void> _logout() async {
    await ApiService.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['Entregas', 'Pendentes', 'Canhotos'];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tab]),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) => v == 'logout' ? _logout() : null,
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text(ApiService.instance.userName ?? ''),
              ),
              const PopupMenuItem(value: 'logout', child: Text('Sair')),
            ],
          ),
        ],
      ),
      body: IndexedStack(index: _tab, children: const [
        TripsPage(),
        PendingPage(),
        ReceiptsPage(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.route_outlined), selectedIcon: Icon(Icons.route), label: 'Rotas'),
          NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: 'Pendentes'),
          NavigationDestination(icon: Icon(Icons.draw_outlined), selectedIcon: Icon(Icons.draw), label: 'Canhotos'),
        ],
      ),
    );
  }
}
