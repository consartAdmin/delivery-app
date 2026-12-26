import 'package:flutter/material.dart';

import 'access_service.dart';
import 'api_service.dart';
import 'models.dart';
import 'new_trip_page.dart';
import 'trip_page.dart';
import 'ui.dart';

/// Rotas do dia. Motorista vê as dele; escritório pode ver todas.
class TripsPage extends StatefulWidget {
  const TripsPage({super.key});

  @override
  State<TripsPage> createState() => _TripsPageState();
}

class _TripsPageState extends State<TripsPage> {
  final _api = ApiService.instance;
  DateTime _day = DateUtils.dateOnly(DateTime.now());
  int? _myDriverId;
  bool _onlyMine = true;
  bool _loading = true;
  String? _error;
  List<Trip> _trips = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      _myDriverId = await _api.myDriverId();
    } catch (_) {}
    await _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final trips = await _api.listTrips(
        from: _day,
        to: _day,
        driverId: _onlyMine ? _myDriverId : null,
      );
      trips.sort((a, b) => _rank(a.status).compareTo(_rank(b.status)));
      setState(() => _trips = trips);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static int _rank(String s) =>
      const {'EM_ROTA': 0, 'PLANEJADA': 1, 'CONCLUIDA': 2}[s] ?? 3;

  void _shift(int days) {
    _day = _day.add(Duration(days: days));
    _load();
  }

  Future<void> _pickDay() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) {
      _day = d;
      _load();
    }
  }

  Future<void> _open(Trip t) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => TripPage(tripId: t.id)));
    _load();
  }

  Future<void> _newTrip() async {
    final trip = await Navigator.push<Trip>(context,
        MaterialPageRoute(builder: (_) => NewTripPage(date: _day, driverId: _myDriverId)));
    if (trip != null && mounted) {
      _day = trip.date ?? _day;
      await _open(trip);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final today = DateUtils.isSameDay(_day, DateTime.now());
    return Scaffold(
      body: Column(children: [
        Row(children: [
          IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
          Expanded(
            child: TextButton.icon(
              onPressed: _pickDay,
              icon: const Icon(Icons.calendar_month),
              label: Text(
                '${today ? 'Hoje' : weekdays[_day.weekday - 1]}, ${fmtDate(_day)}',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
          IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
        ]),
        if (_myDriverId != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              FilterChip(
                label: const Text('Só minhas rotas'),
                selected: _onlyMine,
                onSelected: (v) {
                  _onlyMine = v;
                  _load();
                },
              ),
            ]),
          ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? ErrorView(_error!, onRetry: _load)
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: _trips.isEmpty
                          ? const EmptyView(Icons.route, 'Nenhuma rota neste dia.')
                          : ListView.builder(
                              padding: const EdgeInsets.only(bottom: 96),
                              itemCount: _trips.length,
                              itemBuilder: (_, i) => _TripCard(
                                _trips[i],
                                highlight: _trips[i].status == 'EM_ROTA',
                                onTap: () => _open(_trips[i]),
                                scheme: scheme,
                              ),
                            ),
                    ),
        ),
      ]),
      floatingActionButton: AccessService.instance.allows('montar_rota')
          ? FloatingActionButton.extended(
              heroTag: 'newTrip',
              onPressed: _newTrip,
              icon: const Icon(Icons.add),
              label: const Text('Nova rota'),
            )
          : null,
    );
  }
}

class _TripCard extends StatelessWidget {
  final Trip t;
  final bool highlight;
  final VoidCallback onTap;
  final ColorScheme scheme;
  const _TripCard(this.t, {required this.highlight, required this.onTap, required this.scheme});

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);
    final total = t.stopsTotal;
    final closed = t.stopsDone + t.stopsFailed;
    String right = '';
    if (t.status == 'EM_ROTA' && t.departedAt != null) {
      right = 'Saiu ${fmtTime(t.departedAt)}${t.startKm != null ? ' · km ${t.startKm}' : ''}';
    } else if (t.status == 'CONCLUIDA') {
      right = '${fmtTime(t.departedAt)} – ${fmtTime(t.finishedAt)}';
    }
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: highlight ? scheme.primaryContainer : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              StatusChip(t.status),
              const Spacer(),
              Text(right, style: muted),
            ]),
            const SizedBox(height: 8),
            Text(t.title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(
              [
                if (t.vehicleLabel.isNotEmpty) t.vehicleLabel,
                if (t.driverName != null) 'Motorista: ${t.driverName}',
              ].join(' · '),
              style: muted,
            ),
            if (t.status == 'EM_ROTA' && total > 0) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: closed / total,
                  minHeight: 8,
                  color: okGreen,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: 6),
              Row(children: [
                Text('${t.stopsDone} de $total entregas', style: muted),
                const Spacer(),
                if (t.stopsFailed > 0)
                  Text('${t.stopsFailed} não entregue${t.stopsFailed > 1 ? 's' : ''}',
                      style: TextStyle(color: scheme.error, fontSize: 13)),
              ]),
            ] else ...[
              const SizedBox(height: 6),
              Text(
                [
                  '$total parada${total == 1 ? '' : 's'}',
                  if (t.status == 'CONCLUIDA') '${t.stopsDone} entregues',
                  if (fmtKg(t.totalWeight).isNotEmpty) fmtKg(t.totalWeight),
                ].join(' · '),
                style: muted,
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
