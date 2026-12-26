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

  /// true: rotas em aberto (planejadas e em rota) de qualquer data;
  /// false: rotas de um dia.
  bool _openOnly = true;
  bool _loading = true;
  String? _error;
  List<Trip> _trips = [];

  /// Dia vazio: rotas de 30 dias antes a 30 dias depois, para o usuário
  /// achar uma rota criada em outro dia.
  List<Trip> _nearby = [];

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
      final driver = _onlyMine ? _myDriverId : null;
      final List<Trip> trips;
      if (_openOnly) {
        final r = await Future.wait([
          _api.listTrips(status: 'EM_ROTA', driverId: driver),
          _api.listTrips(status: 'PLANEJADA', driverId: driver),
        ]);
        // Em rota primeiro; planejadas da mais próxima de hoje para a mais antiga.
        trips = [...r[0], ...r[1]];
      } else {
        trips = await _api.listTrips(from: _day, to: _day, driverId: driver);
        trips.sort((a, b) => _rank(a.status).compareTo(_rank(b.status)));
      }
      var nearby = <Trip>[];
      if (trips.isEmpty && !_openOnly) {
        nearby = await _api.listTrips(
          from: _day.subtract(const Duration(days: 30)),
          to: _day.add(const Duration(days: 30)),
          driverId: _onlyMine ? _myDriverId : null,
        );
        nearby.sort((a, b) => (a.date ?? _day)
            .difference(_day)
            .abs()
            .compareTo((b.date ?? _day).difference(_day).abs()));
        if (nearby.length > 10) nearby = nearby.sublist(0, 10);
      }
      setState(() {
        _trips = trips;
        _nearby = nearby;
      });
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
    _openOnly = false;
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
      _openOnly = false;
      _load();
    }
  }

  Future<void> _open(Trip t) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => TripPage(tripId: t.id)));
    _load();
  }

  Future<void> _newTrip() async {
    final trip = await Navigator.push<Trip>(
        context,
        MaterialPageRoute(
            builder: (_) => NewTripPage(date: _day, driverId: _myDriverId)));
    if (trip != null && mounted) {
      _day = trip.date ?? _day;
      await _open(trip);
    }
  }

  /// Dia sem rotas: explica por quê e mostra as rotas de outros dias.
  Widget _empty(ColorScheme scheme) {
    final muted = TextStyle(color: scheme.onSurfaceVariant);
    final filtered = _onlyMine && _myDriverId != null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 96),
      children: [
        Icon(Icons.route, size: 48, color: scheme.outline),
        const SizedBox(height: 8),
        Text(
            _openOnly
                ? 'Nenhuma rota em aberto.'
                : 'Nenhuma rota em ${fmtDate(_day)}.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(
          filtered
              ? 'Mostrando só as rotas em que você é o motorista. '
                  'Desmarque "Só minhas rotas" para ver as rotas de todos.'
              : _myDriverId == null
                  ? 'Seu usuário não está ligado a um motorista no ERP, então '
                      'aparecem as rotas de todos os motoristas.'
                  : _openOnly
                      ? 'Rotas planejadas ou em rota aparecem aqui, de qualquer data. '
                          'Confira no menu ⋮ se o app está na empresa certa.'
                      : 'Use as setas ou o calendário para ver outro dia.',
          textAlign: TextAlign.center,
          style: muted,
        ),
        if (_nearby.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Rotas em outros dias',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          for (final t in _nearby)
            Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: ListTile(
                leading: StatusChip(t.status),
                title: Text(t.title),
                subtitle: Text([
                  if (t.date != null) fmtDate(t.date!),
                  if (t.driverName != null) 'Motorista: ${t.driverName}',
                ].join(' · ')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  if (t.date != null) {
                    _day = DateUtils.dateOnly(t.date!);
                    _load();
                  } else {
                    _open(t);
                  }
                },
              ),
            ),
        ] else ...[
          const SizedBox(height: 16),
          Text('Também não há rotas 30 dias antes ou depois.',
              textAlign: TextAlign.center, style: muted),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final today = DateUtils.isSameDay(_day, DateTime.now());
    return Scaffold(
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                  value: true,
                  label: Text('Em aberto'),
                  icon: Icon(Icons.local_shipping_outlined)),
              ButtonSegment(
                  value: false,
                  label: Text('Por dia'),
                  icon: Icon(Icons.calendar_month)),
            ],
            selected: {_openOnly},
            onSelectionChanged: (v) {
              _openOnly = v.first;
              _load();
            },
          ),
        ),
        if (!_openOnly)
          Row(children: [
            IconButton(
                onPressed: () => _shift(-1),
                icon: const Icon(Icons.chevron_left)),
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
            IconButton(
                onPressed: () => _shift(1),
                icon: const Icon(Icons.chevron_right)),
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
                          ? _empty(scheme)
                          : ListView.builder(
                              padding: const EdgeInsets.only(bottom: 96),
                              itemCount: _trips.length,
                              itemBuilder: (_, i) => _TripCard(
                                _trips[i],
                                highlight: _trips[i].status == 'EM_ROTA',
                                onTap: () => _open(_trips[i]),
                                showDate: _openOnly,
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
  final bool showDate;
  const _TripCard(this.t,
      {required this.highlight,
      required this.onTap,
      required this.scheme,
      this.showDate = false});

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);
    final total = t.stopsTotal;
    final closed = t.stopsDone + t.stopsFailed;
    String right = '';
    if (t.status == 'EM_ROTA' && t.departedAt != null) {
      right =
          'Saiu ${fmtTime(t.departedAt)}${t.startKm != null ? ' · km ${t.startKm}' : ''}';
    } else if (t.status == 'CONCLUIDA') {
      right = '${fmtTime(t.departedAt)} – ${fmtTime(t.finishedAt)}';
    }
    if (showDate && t.date != null) {
      right = right.isEmpty ? fmtDate(t.date!) : '${fmtDate(t.date!)} · $right';
    }
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: highlight ? scheme.primaryContainer : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              StatusChip(t.status),
              const Spacer(),
              Text(right, style: muted),
            ]),
            const SizedBox(height: 8),
            Text(t.title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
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
                  Text(
                      '${t.stopsFailed} não entregue${t.stopsFailed > 1 ? 's' : ''}',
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
