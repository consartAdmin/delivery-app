import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';

void showSnack(BuildContext context, String text, {bool error = false}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text(text),
    backgroundColor: error ? Theme.of(context).colorScheme.error : null,
    duration: Duration(seconds: error ? 6 : 3),
  ));
}

const okGreen = Color(0xFF2E7D32);

({Color bg, Color fg, String label}) statusStyle(String status) =>
    switch (status) {
      'EM_ROTA' => (bg: const Color(0xFFBFE6F7), fg: const Color(0xFF00658A), label: 'EM ROTA'),
      'CONCLUIDA' => (bg: const Color(0xFFC8E6C9), fg: const Color(0xFF1B5E20), label: 'CONCLUÍDA'),
      'CANCELADA' => (bg: const Color(0xFFE0E0E0), fg: const Color(0xFF616161), label: 'CANCELADA'),
      'FALHOU' => (bg: const Color(0xFFFFCDD2), fg: const Color(0xFFB71C1C), label: 'NÃO ENTREGUE'),
      'PENDENTE' => (bg: const Color(0xFFE1E3E5), fg: const Color(0xFF41484D), label: 'PENDENTE'),
      _ => (bg: const Color(0xFFE1E3E5), fg: const Color(0xFF41484D), label: status),
    };

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final s = statusStyle(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: s.bg, borderRadius: BorderRadius.circular(8)),
      child: Text(s.label,
          style: TextStyle(color: s.fg, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

/// Número da parada (verde = entregue, vermelho = não entregue).
class StopBadge extends StatelessWidget {
  final Stop stop;
  final int number;
  final bool current;
  const StopBadge(this.stop, this.number, {super.key, this.current = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (Color bg, Widget child) = switch (stop.status) {
      'CONCLUIDA' => (okGreen, const Icon(Icons.check, size: 18, color: Colors.white)),
      'FALHOU' => (scheme.error, const Icon(Icons.close, size: 18, color: Colors.white)),
      _ => (
          current ? scheme.primary : scheme.outline,
          Text('$number',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        ),
    };
    return CircleAvatar(radius: 16, backgroundColor: bg, child: child);
  }
}

class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorView(this.message, {super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.cloud_off, size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonal(onPressed: onRetry, child: const Text('Tentar novamente')),
          ]),
        ),
      );
}

class EmptyView extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyView(this.icon, this.text, {super.key});

  @override
  Widget build(BuildContext context) => ListView(children: [
        const SizedBox(height: 120),
        Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center),
      ]);
}

Future<void> openUri(BuildContext context, Uri uri) async {
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showSnack(context, 'Não foi possível abrir.', error: true);
  } catch (_) {
    if (context.mounted) showSnack(context, 'Não foi possível abrir.', error: true);
  }
}

String digits(String s) => s.replaceAll(RegExp(r'\D'), '');

Future<void> callPhone(BuildContext context, String phone) =>
    openUri(context, Uri(scheme: 'tel', path: digits(phone)));

Future<void> whatsapp(BuildContext context, String phone) {
  var d = digits(phone);
  if (d.length <= 11) d = '55$d';
  return openUri(context, Uri.https('wa.me', '/$d'));
}

Future<void> openGoogleMaps(BuildContext context, Stop s) => openUri(
    context,
    Uri.https('www.google.com', '/maps/dir/',
        {'api': '1', 'destination': s.mapsQuery, 'travelmode': 'driving'}));

Future<void> openWaze(BuildContext context, Stop s) =>
    openUri(context, Uri.https('waze.com', '/ul', {'q': s.mapsQuery, 'navigate': 'yes'}));

/// Pergunta um número (km do hodômetro). null = cancelou; 0 dígitos = sem km.
Future<int?> askKm(BuildContext context, String title, {int? initial}) async {
  final ctrl = TextEditingController(text: initial?.toString() ?? '');
  final res = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Km do hodômetro (opcional)'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('OK')),
      ],
    ),
  );
  if (res == null) return null;
  return int.tryParse(digits(res)) ?? -1;
}
