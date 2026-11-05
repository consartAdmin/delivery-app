import 'package:flutter/material.dart';

import 'api_service.dart';
import 'canhoto_page.dart';
import 'models.dart';
import 'ui.dart';

/// Detalhe da parada: cliente, endereço, itens e ações de entrega.
/// Volta (pop) com a rota atualizada quando a parada é concluída.
class StopPage extends StatefulWidget {
  final Stop stop;
  final int number;
  final int total;
  final bool tripRunning;
  const StopPage({
    super.key,
    required this.stop,
    required this.number,
    required this.total,
    required this.tripRunning,
  });

  @override
  State<StopPage> createState() => _StopPageState();
}

class _StopPageState extends State<StopPage> {
  final _api = ApiService.instance;
  List<StopItem>? _items;
  String? _itemsError;
  bool _busy = false;

  Stop get s => widget.stop;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    try {
      final items = await _api.stopItems(s.id);
      if (mounted) setState(() => _items = items);
    } catch (e) {
      if (mounted) setState(() => _itemsError = e.toString());
    }
  }

  Future<void> _deliver() async {
    final trip = await Navigator.push<Trip>(
        context, MaterialPageRoute(builder: (_) => CanhotoPage(stop: s)));
    if (trip != null && mounted) Navigator.pop(context, trip);
  }

  Future<void> _fail() async {
    const reasons = [
      'Cliente ausente / fechado',
      'Endereço não encontrado',
      'Cliente recusou a mercadoria',
      'Sem tempo na rota',
    ];
    final ctrl = TextEditingController();
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
            left: 16, right: 16, top: 16, bottom: MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Por que não foi entregue?', style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final r in reasons)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.report_outlined),
              title: Text(r),
              onTap: () => Navigator.pop(ctx, r),
            ),
          TextField(
            controller: ctrl,
            decoration: const InputDecoration(labelText: 'Outro motivo'),
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Confirmar'),
          ),
        ]),
      ),
    );
    if (reason == null || reason.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final gps = await currentGps();
      final trip = await _api.setStopStatus(s.id, 'FALHOU',
          failureReason: reason.trim(), gps: gps);
      if (mounted) Navigator.pop(context, trip);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reopen() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reabrir parada?'),
        content: const Text('A parada volta para pendente e o canhoto registrado é apagado.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reabrir')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final trip = await _api.setStopStatus(s.id, 'PENDENTE');
      if (mounted) Navigator.pop(context, trip);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);
    return Scaffold(
      appBar: AppBar(
        title: Text('Parada ${widget.number} de ${widget.total}'),
        actions: [
          if (!s.isPending)
            IconButton(
                tooltip: 'Reabrir', onPressed: _busy ? null : _reopen, icon: const Icon(Icons.undo)),
        ],
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Card(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          color: scheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(s.recipientName,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                ),
                if (!s.isPending) StatusChip(s.status),
              ]),
              if (s.taxId != null) Text('CPF/CNPJ ${s.taxId}', style: muted),
              const SizedBox(height: 8),
              if (s.streetLine.isNotEmpty)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.place_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.streetLine),
                      if (s.cityLine.isNotEmpty) Text(s.cityLine, style: muted),
                    ]),
                  ),
                ]),
              if (s.phone != null) ...[
                const SizedBox(height: 6),
                Row(children: [
                  const Icon(Icons.call_outlined, size: 18),
                  const SizedBox(width: 6),
                  Text(s.phone!),
                ]),
              ],
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: FilledButton(
                      onPressed: s.mapsQuery.isEmpty ? null : () => openGoogleMaps(context, s),
                      child: const Text('Google Maps')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                      onPressed: s.mapsQuery.isEmpty ? null : () => openWaze(context, s),
                      child: const Text('Waze')),
                ),
                if (s.phone != null) ...[
                  const SizedBox(width: 8),
                  IconButton.outlined(
                      onPressed: () => callPhone(context, s.phone!),
                      icon: const Icon(Icons.call_outlined)),
                  IconButton.outlined(
                      onPressed: () => whatsapp(context, s.phone!),
                      icon: const Icon(Icons.chat_outlined)),
                ],
              ]),
            ]),
          ),
        ),
        if (s.status == 'CONCLUIDA') _ProofCard(stop: s),
        if (s.status == 'FALHOU')
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: ListTile(
              leading: Icon(Icons.report_outlined, color: scheme.error),
              title: const Text('Não entregue'),
              subtitle: Text('${s.failureReason ?? ''} · ${fmtTime(s.completedAt)}'),
            ),
          ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.docs, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              Text(
                [
                  if (s.volumes != null) '${s.volumes} volume${s.volumes == 1 ? '' : 's'}',
                  if (fmtKg(s.grossWeight).isNotEmpty) fmtKg(s.grossWeight),
                  if (s.amount != null) fmtMoney(s.amount),
                ].join(' · '),
                style: muted,
              ),
              const SizedBox(height: 8),
              if (_items == null && _itemsError == null)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: LinearProgressIndicator(),
                )
              else if (_itemsError != null)
                Text('Itens indisponíveis: $_itemsError', style: muted)
              else if (_items!.isEmpty)
                Text('Sem itens.', style: muted)
              else
                for (final it in _items!)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(child: Text(it.description)),
                      Text('${fmtQty(it.quantity)} ${it.unit ?? ''}'.trim(),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ]),
                  ),
            ]),
          ),
        ),
        if (s.notes != null)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: ListTile(title: const Text('Observação'), subtitle: Text(s.notes!)),
          ),
      ]),
      bottomNavigationBar: s.isPending
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (!widget.tripRunning)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('Inicie a rota para registrar entregas.', style: muted),
                    ),
                  Row(children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                              foregroundColor: scheme.error, side: BorderSide(color: scheme.error)),
                          onPressed: _busy || !widget.tripRunning ? null : _fail,
                          icon: const Icon(Icons.close),
                          label: const Text('Não entregue'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: okGreen),
                          onPressed: _busy || !widget.tripRunning ? null : _deliver,
                          icon: const Icon(Icons.check),
                          label: const Text('Entregar / Canhoto'),
                        ),
                      ),
                    ),
                  ]),
                ]),
              ),
            )
          : null,
    );
  }
}

/// Canhoto já registrado: quem recebeu, assinatura e foto.
class _ProofCard extends StatelessWidget {
  final Stop stop;
  const _ProofCard({required this.stop});

  @override
  Widget build(BuildContext context) {
    final api = ApiService.instance;
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.verified_outlined, color: okGreen),
            SizedBox(width: 6),
            Text('Canhoto', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          ]),
          const SizedBox(height: 6),
          Text('Recebido por ${stop.receivedBy ?? '-'}'
              '${stop.receiverDocument != null ? ' · ${stop.receiverDocument}' : ''}'),
          Text('${stop.completedAt != null ? fmtDate(stop.completedAt!) : ''} ${fmtTime(stop.completedAt)}',
              style: muted),
          if (stop.hasSignature) ...[
            const SizedBox(height: 8),
            Container(
              height: 120,
              width: double.infinity,
              color: Colors.white,
              child: Image.network(api.stopImageUrl(stop.id, 'signature'),
                  headers: api.authHeaders,
                  errorBuilder: (_, __, ___) => const Center(child: Text('Assinatura indisponível'))),
            ),
          ],
          if (stop.hasPhoto) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(api.stopImageUrl(stop.id, 'photo'),
                  headers: api.authHeaders,
                  height: 180,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Text('Foto indisponível')),
            ),
          ],
        ]),
      ),
    );
  }
}
