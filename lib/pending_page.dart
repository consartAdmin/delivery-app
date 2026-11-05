import 'package:flutter/material.dart';

import 'api_service.dart';
import 'models.dart';
import 'ui.dart';

/// Pedidos e orçamentos ainda sem rota de entrega (somente consulta).
class PendingPage extends StatefulWidget {
  const PendingPage({super.key});

  @override
  State<PendingPage> createState() => _PendingPageState();
}

class _PendingPageState extends State<PendingPage> {
  List<Source>? _rows;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final api = ApiService.instance;
      final r = await Future.wait([api.listSources('PEDIDO'), api.listSources('ORCAMENTO')]);
      final all = r.expand((l) => l).toList()
        ..sort((a, b) => (a.issueDate ?? DateTime(0)).compareTo(b.issueDate ?? DateTime(0)));
      if (mounted) setState(() => _rows = all);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) return ErrorView(_error!, onRetry: _load);
    final rows = _rows;
    if (rows == null) return const Center(child: CircularProgressIndicator());
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13);
    return RefreshIndicator(
      onRefresh: _load,
      child: rows.isEmpty
          ? const EmptyView(Icons.inventory_2_outlined, 'Nenhum pedido ou orçamento esperando entrega.')
          : ListView.separated(
              itemCount: rows.length + 1,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Text('${rows.length} documento${rows.length == 1 ? '' : 's'} sem rota. '
                        'Use "Nova rota" para programar.', style: muted),
                  );
                }
                final s = rows[i - 1];
                return ListTile(
                  leading: Icon(s.sourceType == 'PEDIDO' ? Icons.receipt_long_outlined : Icons.request_quote_outlined),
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
}
