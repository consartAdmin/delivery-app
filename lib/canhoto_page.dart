import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:signature/signature.dart';

import 'api_service.dart';
import 'models.dart';
import 'ui.dart';

/// Posição atual (ou null se o GPS estiver desligado / sem permissão).
Future<GpsFix?> currentGps() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      return null;
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );
    return GpsFix(p.latitude, p.longitude, p.accuracy);
  } catch (_) {
    try {
      final p = await Geolocator.getLastKnownPosition();
      return p == null ? null : GpsFix(p.latitude, p.longitude, p.accuracy);
    } catch (_) {
      return null;
    }
  }
}

/// Canhoto digital: nome e documento de quem recebe, assinatura na tela,
/// foto opcional. GPS e horário são gravados junto.
class CanhotoPage extends StatefulWidget {
  final Stop stop;
  const CanhotoPage({super.key, required this.stop});

  @override
  State<CanhotoPage> createState() => _CanhotoPageState();
}

class _CanhotoPageState extends State<CanhotoPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _doc = TextEditingController();
  final _sign = SignatureController(
    penStrokeWidth: 3,
    penColor: const Color(0xFF1A237E),
    exportBackgroundColor: Colors.white,
  );
  final List<Uint8List> _photos = [];
  Future<GpsFix?>? _gps;
  bool _saving = false;
  bool _scrollLocked = false;

  @override
  void initState() {
    super.initState();
    _gps = currentGps(); // começa a buscar o GPS enquanto o cliente assina
  }

  @override
  void dispose() {
    _name.dispose();
    _doc.dispose();
    _sign.dispose();
    super.dispose();
  }

  Future<void> _takePhoto(ImageSource source) async {
    try {
      final x = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 70,
      );
      if (x == null) return;
      final bytes = await x.readAsBytes();
      setState(() {
        _photos
          ..clear()
          ..add(bytes);
      });
    } catch (e) {
      if (mounted) showSnack(context, 'Câmera indisponível: $e', error: true);
    }
  }

  Future<void> _confirm() async {
    if (!_form.currentState!.validate()) return;
    if (_sign.isEmpty) {
      showSnack(context, 'Peça para o cliente assinar no quadro.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final png = await _sign.toPngBytes(height: 300, width: 900);
      final gps = await _gps;
      final trip = await ApiService.instance.setStopStatus(
        widget.stop.id,
        'CONCLUIDA',
        receivedBy: _name.text.trim(),
        receiverDocument: _doc.text.trim().isEmpty ? null : _doc.text.trim(),
        signaturePng: png,
        photoJpeg: _photos.isEmpty ? null : _photos.first,
        gps: gps,
      );
      if (!mounted) return;
      showSnack(context, 'Entrega confirmada.');
      Navigator.pop(context, trip);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = widget.stop;
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);
    final vol = s.volumes != null ? ' (${s.volumes} volume${s.volumes == 1 ? '' : 's'})' : '';
    return Scaffold(
      appBar: AppBar(title: const Text('Canhoto de entrega')),
      body: Form(
        key: _form,
        child: ListView(
          physics: _scrollLocked ? const NeverScrollableScrollPhysics() : null,
          padding: const EdgeInsets.all(16),
          children: [
            Text('Recebemos de CONSART os produtos de ${s.docs}$vol.', style: muted),
            const SizedBox(height: 14),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nome de quem recebeu *'),
              validator: (v) => (v == null || v.trim().length < 2) ? 'Informe o nome' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _doc,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'CPF / RG'),
            ),
            const SizedBox(height: 16),
            Row(children: [
              const Text('Assinatura do cliente *', style: TextStyle(fontWeight: FontWeight.w600)),
              const Spacer(),
              TextButton(onPressed: () => _sign.clear(), child: const Text('Limpar')),
            ]),
            // Trava a rolagem enquanto o cliente assina
            Listener(
              onPointerDown: (_) => setState(() => _scrollLocked = true),
              onPointerUp: (_) => setState(() => _scrollLocked = false),
              onPointerCancel: (_) => setState(() => _scrollLocked = false),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: scheme.outline, width: 1.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                child: Signature(
                  controller: _sign,
                  height: 200,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(children: [
              OutlinedButton.icon(
                onPressed: () => _takePhoto(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Foto (opcional)'),
              ),
              IconButton(
                tooltip: 'Escolher da galeria',
                onPressed: () => _takePhoto(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: FutureBuilder<GpsFix?>(
                  future: _gps,
                  builder: (_, snap) => Text(
                    snap.connectionState != ConnectionState.done
                        ? 'Buscando GPS…'
                        : snap.data != null
                            ? 'GPS e horário serão salvos'
                            : 'GPS indisponível (só horário)',
                    style: muted,
                  ),
                ),
              ),
            ]),
            if (_photos.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(_photos.first, height: 140, fit: BoxFit.cover),
                  ),
                  Positioned(
                    right: 4,
                    top: 4,
                    child: IconButton.filledTonal(
                      onPressed: () => setState(_photos.clear),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                ]),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: okGreen),
              onPressed: _saving ? null : _confirm,
              icon: _saving
                  ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check),
              label: const Text('Confirmar entrega'),
            ),
          ),
        ),
      ),
    );
  }
}
