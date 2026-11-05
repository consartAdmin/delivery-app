import 'dart:async';

import 'package:flutter/material.dart';

import 'api_service.dart';
import 'models.dart';
import 'ui.dart';

/// Monta uma rota nova (data, motorista, veículo e documentos pendentes)
/// ou, com [addToTrip], só adiciona paradas a uma rota existente.
class NewTripPage extends StatefulWidget {
  final DateTime? date;
  final int? driverId;
  final Trip? addToTrip;
  const NewTripPage({super.key, this.date, this.driverId, this.addToTrip});

  @override
  State<NewTripPage> createState() => _NewTripPageState();
}

class _NewTripPageState extends State<NewTripPage> {
  final _api = ApiService.instance;
  final _name = TextEditingController();
  final _search = TextEditingController();
  late DateTime _date = widget.date ?? DateUtils.dateOnly(DateTime.now());
  int? _driverId;
  int? _vehicleId;
  List<Driver> _drivers = [];
  List<Vehicle> _vehicles = [];

  String _type = 'TODOS'; // TODOS, PEDIDO, ORCAMENTO, NFE
  List<Source> _sources = [];
  final Map<String, Source> _selected = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;
  Timer? _debounce;

  bool get _adding => widget.addToTrip != null;

  @override
  void initState() {
    super.initState();
    _driverId = widget.driverId;
    if (!_adding) _loadCatalogs();
    _loadSources();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _name.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadCatalogs() async {
    try {
      final r = await Future.wait([_api.listDrivers(), _api.listVehicles()]);
      if (!mounted) return;
      setState(() {
        _drivers = r[0] as List<Driver>;
        _vehicles = r[1] as List<Vehicle>;
        if (_driverId != null && !_drivers.any((d) => d.id == _driverId)) _driverId = null;
        if (_vehicles.length == 1) _vehicleId = _vehicles.first.id;
      });
    } catch (e) {
      if (mounted) showSnack(context, 'Motoristas/veículos: $e', error: true);
    }
  }

  Future<void> _loadSources() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final types = _type == 'TODOS' ? ['PEDIDO', 'ORCAMENTO'] : [_type];
      final lists = await Future.wait(types.map((t) => _api.listSources(t, q: _search.text)));
      final all = lists.expand((l) => l).toList()
        ..sort((a, b) => (b.issueDate ?? DateTime(0)).compareTo(a.issueDate ?? DateTime(0)));
      if (mounted) setState(() => _sources = all);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _loadSources);
  }

  double get _selectedKg =>
      _selected.values.fold(0.0, (sum, s) => sum + (s.grossWeight ?? 0));

  Future<void> _pickDate() async {
    final d = await showDatePicker(
        context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    if (_selected.isEmpty && _adding) return;
    setState(() => _saving = true);
    try {
      final sources = _selected.values.toList();
      final trip = _adding
          ? await _api.addStops(widget.addToTrip!.id, sources)
          : await _api.createTrip(
              date: _date,
              name: _name.text,
              driverId: _driverId,
              vehicleId: _vehicleId,
              sources: sources,
            );
      if (mounted) Navigator.pop(context, trip);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);
    final n = _selected.length;
    final kg = fmtKg(_selectedKg);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        title: Text(_adding ? 'Adicionar paradas' : 'Nova rota'),
      ),
      body: Column(children: [
        if (!_adding)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: InkWell(
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Data'),
                      child: Text(fmtDate(_date)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'Nome da rota', hintText: 'ex.: Centro'),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('d${_drivers.length}'),
                    initialValue: _driverId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Motorista'),
                    items: [
                      for (final d in _drivers)
                        DropdownMenuItem(value: d.id, child: Text(d.name, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _driverId = v),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('v${_vehicles.length}'),
                    initialValue: _vehicleId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Veículo'),
                    items: [
                      for (final v in _vehicles)
                        DropdownMenuItem(value: v.id, child: Text(v.label, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _vehicleId = v),
                  ),
                ),
              ]),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(children: [
            const Text('Pendentes para entrega', style: TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            Text('$n selecionado${n == 1 ? '' : 's'}', style: muted),
          ]),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            for (final (k, label) in const [
              ('TODOS', 'Todos'),
              ('PEDIDO', 'Pedidos'),
              ('ORCAMENTO', 'Orçamentos'),
              ('NFE', 'NF-e'),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(label),
                  selected: _type == k,
                  onSelected: (_) {
                    _type = k;
                    _loadSources();
                  },
                ),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            controller: _search,
            onChanged: _onSearch,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Buscar cliente, número, bairro…',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? ErrorView(_error!, onRetry: _loadSources)
                  : _sources.isEmpty
                      ? const EmptyView(Icons.inventory_2_outlined, 'Nada pendente para entrega.')
                      : ListView.builder(
                          itemCount: _sources.length,
                          itemBuilder: (_, i) {
                            final s = _sources[i];
                            final sel = _selected.containsKey(s.key);
                            return CheckboxListTile(
                              value: sel,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(s.recipientName,
                                  style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                [
                                  s.docs,
                                  if (s.place.isNotEmpty) s.place,
                                  if (fmtKg(s.grossWeight).isNotEmpty) fmtKg(s.grossWeight),
                                ].join(' · '),
                              ),
                              onChanged: (v) => setState(() {
                                if (v == true) {
                                  _selected[s.key] = s;
                                } else {
                                  _selected.remove(s.key);
                                }
                              }),
                            );
                          },
                        ),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: 48,
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving || (_adding && n == 0) ? null : _save,
                child: Text(_adding
                    ? 'Adicionar $n parada${n == 1 ? '' : 's'}${kg.isNotEmpty ? ' · $kg' : ''}'
                    : n == 0
                        ? 'Criar rota vazia'
                        : 'Criar rota com $n parada${n == 1 ? '' : 's'}${kg.isNotEmpty ? ' · $kg' : ''}'),
              ),
            ),
            const SizedBox(height: 4),
            Text('Depois arraste para definir a ordem de entrega', style: muted),
          ]),
        ),
      ),
    );
  }
}
