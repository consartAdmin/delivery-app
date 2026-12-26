import 'dart:async';

import 'package:flutter/material.dart';

import 'access_service.dart';
import 'api_service.dart';
import 'models.dart';
import 'new_trip_page.dart';
import 'trip_page.dart';
import 'ui.dart';

/// Pedidos e orçamentos ainda sem rota de entrega.
class PendingPage extends StatefulWidget {
  const PendingPage({super.key});

  /// O ERP devolve no máximo esta quantidade por tipo (mais recentes primeiro).
  static const pageLimit = 200;

  @override
  State<PendingPage> createState() => _PendingPageState();
}

class _PendingPageState extends State<PendingPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<Source>? _rows;
  bool _limited = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final api = ApiService.instance;
      final q = _search.text;
      final r = await Future.wait(
          [api.listSources('PEDIDO', q: q), api.listSources('ORCAMENTO', q: q)]);
      final limited = r.any((l) => l.length >= PendingPage.pageLimit);
      final all = r.expand((l) => l).toList()
        ..sort((a, b) => (b.issueDate ?? DateTime(0)).compareTo(a.issueDate ?? DateTime(0)));
      if (mounted) {
        setState(() {
          _rows = all;
          _limited = limited;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _load);
  }

  Future<void> _newTrip() async {
    int? driverId;
    try {
      driverId = await ApiService.instance.myDriverId();
    } catch (_) {}
    if (!mounted) return;
    final trip = await Navigator.push<Trip>(
        context,
        MaterialPageRoute(
            builder: (_) => NewTripPage(
                date: DateUtils.dateOnly(DateTime.now()), driverId: driverId)));
    if (trip != null && mounted) {
      await Navigator.push(
          context, MaterialPageRoute(builder: (_) => TripPage(tripId: trip.id)));
      _load();
    }
  }

  String _header(int n, bool canBuild) {
    final count = _limited
        ? 'Mostrando os $n documentos sem rota mais recentes '
            '(até ${PendingPage.pageLimit} pedidos e ${PendingPage.pageLimit} orçamentos). '
            'Use a busca para achar outros.'
        : '$n documento${n == 1 ? '' : 's'} sem rota.';
    return canBuild
        ? '$count Toque em "Nova rota" para programar.'
        : '$count Para montar rotas pelo app, a Consart precisa liberar '
            '"Montar rotas" para a empresa (painel da Consart, aba Aplicativos).';
  }

  @override
  Widget build(BuildContext context) {
    final canBuild = AccessService.instance.allows('montar_rota');
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13);
    final rows = _rows;
    Widget body;
    if (_error != null) {
      body = ErrorView(_error!, onRetry: _load);
    } else if (rows == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: rows.isEmpty
            ? EmptyView(
                Icons.inventory_2_outlined,
                _search.text.trim().isEmpty
                    ? 'Nenhum pedido ou orçamento esperando entrega.'
                    : 'Nada encontrado para "${_search.text.trim()}".')
            : ListView.separated(
                padding: const EdgeInsets.only(bottom: 96),
                itemCount: rows.length + 1,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Text(_header(rows.length, canBuild), style: muted),
                    );
                  }
                  final s = rows[i - 1];
                  return ListTile(
                    leading: Icon(s.sourceType == 'PEDIDO'
                        ? Icons.receipt_long_outlined
                        : Icons.request_quote_outlined),
                    title: Text(s.recipientName),
                    subtitle: Text([
                      s.docs,
                      if (s.issueDate != null) fmtDate(s.issueDate!),
                      if (s.place.isNotEmpty) s.place,
                    ].join(' · ')),
                    trailing: Text(fmtMoney(s.amount), style: muted),
                  );
                },
              ),
      );
    }
    return Scaffold(
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            controller: _search,
            onChanged: _onSearch,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: const InputDecoration(
              hintText: 'Buscar cliente, número, bairro…',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        Expanded(child: body),
      ]),
      floatingActionButton: canBuild
          ? FloatingActionButton.extended(
              heroTag: 'newTripPending',
              onPressed: _newTrip,
              icon: const Icon(Icons.add),
              label: const Text('Nova rota'),
            )
          : null,
    );
  }
}
