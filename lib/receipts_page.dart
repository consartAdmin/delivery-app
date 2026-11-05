import 'package:flutter/material.dart';

import 'api_service.dart';
import 'models.dart';
import 'stop_page.dart';
import 'ui.dart';

/// Canhotos registrados nos últimos dias (entregas concluídas).
class ReceiptsPage extends StatefulWidget {
  const ReceiptsPage({super.key});

  @override
  State<ReceiptsPage> createState() => _ReceiptsPageState();
}

class _ReceiptsPageState extends State<ReceiptsPage> {
  int _days = 7;
  List<(Trip, Stop)>? _rows;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _rows = null;
    });
    try {
      final api = ApiService.instance;
      final today = DateUtils.dateOnly(DateTime.now());
      final trips = await api.listTrips(
          from: today.subtract(Duration(days: _days - 1)), to: today);
      final withDone = trips.where((t) => t.stopsDone > 0).toList();
      final full = await Future.wait(withDone.map((t) => api.getTrip(t.id)));
      final rows = <(Trip, Stop)>[
        for (final t in full)
          for (final s in t.stops)
            if (s.status == 'CONCLUIDA') (t, s),
      ]..sort((a, b) =>
          (b.$2.completedAt ?? DateTime(0)).compareTo(a.$2.completedAt ?? DateTime(0)));
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Row(children: [
          for (final d in const [1, 7, 30])
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(d == 1 ? 'Hoje' : '$d dias'),
                selected: _days == d,
                onSelected: (_) {
                  _days = d;
                  _load();
                },
              ),
            ),
        ]),
      ),
      Expanded(
        child: _error != null
            ? ErrorView(_error!, onRetry: _load)
            : _rows == null
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _rows!.isEmpty
                        ? const EmptyView(Icons.draw_outlined, 'Nenhum canhoto no período.')
                        : ListView.separated(
                            itemCount: _rows!.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final (t, s) = _rows![i];
                              return ListTile(
                                leading: Icon(
                                  s.hasSignature ? Icons.draw : Icons.check_circle_outline,
                                  color: okGreen,
                                ),
                                title: Text(s.recipientName),
                                subtitle: Text(
                                    '${s.docs} · ${s.receivedBy ?? '-'}\n'
                                    '${s.completedAt != null ? fmtDate(s.completedAt!) : ''} '
                                    '${fmtTime(s.completedAt)} · ${t.title}'),
                                isThreeLine: true,
                                trailing: s.hasPhoto ? Icon(Icons.photo_outlined, color: muted.color) : null,
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => StopPage(
                                      stop: s,
                                      number: s.order,
                                      total: t.stopsTotal,
                                      tripRunning: false,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
      ),
    ]);
  }
}
