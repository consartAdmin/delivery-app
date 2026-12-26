import 'package:flutter/material.dart';

import 'access_service.dart';
import 'api_service.dart';
import 'models.dart';
import 'new_trip_page.dart';
import 'stop_page.dart';
import 'ui.dart';

class TripPage extends StatefulWidget {
  final int tripId;
  const TripPage({super.key, required this.tripId});

  @override
  State<TripPage> createState() => _TripPageState();
}

class _TripPageState extends State<TripPage> {
  final _api = ApiService.instance;
  Trip? _trip;
  List<Stop> _stops = [];
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _set(Trip t) => setState(() {
        _trip = t;
        _stops = t.activeStops;
        _error = null;
      });

  Future<void> _load() async {
    try {
      _set(await _api.getTrip(widget.tripId));
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  Future<void> _run(Future<Trip> Function() fn, {String? done}) async {
    setState(() => _busy = true);
    try {
      _set(await fn());
      if (done != null && mounted) showSnack(context, done);
    } catch (e) {
      if (mounted) showSnack(context, _friendly(e.toString()), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _friendly(String e) => switch (e) {
        'DRIVER_REQUIRED' => 'Escolha o motorista da rota antes de iniciar.',
        'VEHICLE_REQUIRED' => 'Escolha o veículo da rota antes de iniciar.',
        'TRIP_WITHOUT_STOPS' => 'A rota não tem paradas.',
        'PENDING_STOPS' => 'Ainda há paradas pendentes. Entregue ou marque como não entregue.',
        _ => e,
      };

  Future<void> _start() async {
    final km = await askKm(context, 'Iniciar rota');
    if (km == null) return;
    await _run(() => _api.setTripStatus(widget.tripId, 'EM_ROTA', km: km < 0 ? null : km),
        done: 'Rota iniciada. Boa viagem!');
  }

  Future<void> _finish() async {
    final km = await askKm(context, 'Finalizar rota');
    if (km == null) return;
    await _run(() => _api.setTripStatus(widget.tripId, 'CONCLUIDA', km: km < 0 ? null : km),
        done: 'Rota finalizada.');
  }

  Future<void> _reorder(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex--;
    final list = [..._stops];
    list.insert(newIndex, list.removeAt(oldIndex));
    setState(() => _stops = list);
    await _run(() => _api.reorderStops(widget.tripId, list.map((s) => s.id).toList()));
  }

  Future<void> _addStops() async {
    final t = await Navigator.push<Trip>(context,
        MaterialPageRoute(builder: (_) => NewTripPage(addToTrip: _trip)));
    if (t != null) _set(t);
  }

  Future<void> _openStop(Stop s) async {
    final t = await Navigator.push<Trip>(
      context,
      MaterialPageRoute(
        builder: (_) => StopPage(
          stop: s,
          number: _stops.indexOf(s) + 1,
          total: _stops.length,
          tripRunning: _trip?.status == 'EM_ROTA',
        ),
      ),
    );
    if (t != null) {
      _set(t);
    } else {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _trip;
    final scheme = Theme.of(context).colorScheme;
    if (t == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Rota')),
        body: _error != null
            ? ErrorView(_error!, onRetry: _load)
            : const Center(child: CircularProgressIndicator()),
      );
    }
    final pending = _stops.where((s) => s.isPending).toList();
    final current = pending.isNotEmpty ? pending.first : null;
    final km = t.startKm != null && t.endKm != null ? ' · ${t.endKm! - t.startKm!} km' : '';
    return Scaffold(
      appBar: AppBar(
        title: Text(t.title),
        actions: [
          if (t.editable && AccessService.instance.allows('montar_rota'))
            IconButton(
              tooltip: 'Adicionar paradas',
              onPressed: _busy ? null : _addStops,
              icon: const Icon(Icons.add_location_alt_outlined),
            ),
        ],
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3), child: LinearProgressIndicator())
            : null,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  StatusChip(t.status),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${t.stopsDone}/${t.stopsTotal} entregues$km'
                      '${t.vehicleLabel.isNotEmpty ? ' · ${t.vehicleLabel}' : ''}',
                      style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                    ),
                  ),
                ]),
                if (pending.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: () => openUri(context, googleMapsRoute(pending)),
                      icon: const Icon(Icons.map_outlined),
                      label: Text(pending.length > 10
                          ? 'Abrir próximas 10 paradas no Google Maps'
                          : 'Abrir rota no Google Maps'),
                    ),
                  ),
                ],
                if (t.editable && pending.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Segure e arraste ⠿ para mudar a ordem.',
                        style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
                  ),
              ]),
            ),
          ),
          if (_stops.isEmpty)
            const SliverFillRemaining(
              child: Center(child: Text('Nenhuma parada. Toque em + para adicionar.')),
            )
          else
            SliverReorderableList(
              itemCount: _stops.length,
              onReorder: t.editable ? _reorder : (_, __) {},
              itemBuilder: (ctx, i) {
                final s = _stops[i];
                return _StopTile(
                  key: ValueKey(s.id),
                  stop: s,
                  index: i,
                  current: identical(s, current) && t.status == 'EM_ROTA',
                  draggable: t.editable,
                  onTap: () => _openStop(s),
                );
              },
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ]),
      ),
      bottomNavigationBar: switch (t.status) {
        'PLANEJADA' => _BottomButton(
            child: FilledButton.icon(
              onPressed: _busy ? null : _start,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Iniciar rota'),
            ),
          ),
        'EM_ROTA' => _BottomButton(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _finish,
              icon: const Icon(Icons.flag_outlined),
              label: Text(pending.isEmpty
                  ? 'Finalizar rota'
                  : 'Finalizar rota (${pending.length} pendente${pending.length > 1 ? 's' : ''})'),
            ),
          ),
        _ => null,
      },
    );
  }
}

class _BottomButton extends StatelessWidget {
  final Widget child;
  const _BottomButton({required this.child});
  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(height: 48, child: child),
        ),
      );
}

class _StopTile extends StatelessWidget {
  final Stop stop;
  final int index;
  final bool current;
  final bool draggable;
  final VoidCallback onTap;
  const _StopTile({
    super.key,
    required this.stop,
    required this.index,
    required this.current,
    required this.draggable,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = stop;
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);
    final subtitle = switch (s.status) {
      'CONCLUIDA' => '${s.docs} · Recebido${s.receivedBy != null ? ' por ${s.receivedBy}' : ''}'
          ' · ${fmtTime(s.completedAt)}',
      'FALHOU' => '${s.docs} · ${s.failureReason ?? 'Não entregue'}',
      _ => null,
    };
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      color: current ? scheme.primaryContainer.withValues(alpha: 0.6) : null,
      shape: current
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: scheme.primary, width: 2))
          : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Column(children: [
            Row(children: [
              StopBadge(s, index + 1, current: current),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.recipientName,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  if (subtitle != null)
                    Text(subtitle, style: muted)
                  else ...[
                    if (s.streetLine.isNotEmpty) Text(s.streetLine, style: muted),
                    Text(
                      [
                        s.docs,
                        if (s.volumes != null) '${s.volumes} vol',
                        if (s.amount != null) fmtMoney(s.amount),
                      ].join(' · '),
                      style: muted,
                    ),
                  ],
                ]),
              ),
              if (draggable)
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(Icons.drag_indicator),
                  ),
                )
              else
                const SizedBox(width: 8),
            ]),
            if (current) ...[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => openGoogleMaps(context, s),
                      icon: const Icon(Icons.navigation_outlined),
                      label: const Text('Navegar'),
                    ),
                  ),
                  if (s.phone != null) ...[
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      onPressed: () => callPhone(context, s.phone!),
                      icon: const Icon(Icons.call_outlined),
                    ),
                    IconButton.outlined(
                      onPressed: () => whatsapp(context, s.phone!),
                      icon: const Icon(Icons.chat_outlined),
                    ),
                  ],
                ]),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
