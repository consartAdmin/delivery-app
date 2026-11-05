// Modelos do módulo de Entregas do ERP (/api/delivery-trips).

int? toInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

double? toDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString().replaceAll(',', '.'));
}

String? str(dynamic v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

DateTime? toDate(dynamic v) {
  final s = str(v);
  if (s == null) return null;
  return DateTime.tryParse(s)?.toLocal();
}

String two(int n) => n.toString().padLeft(2, '0');

String fmtDate(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year}';

String fmtTime(DateTime? d) => d == null ? '' : '${two(d.hour)}:${two(d.minute)}';

String fmtMoney(double? v) {
  if (v == null) return '';
  final neg = v < 0;
  final cents = (v.abs() * 100).round();
  final intPart = (cents ~/ 100).toString();
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write('.');
    buf.write(intPart[i]);
  }
  return '${neg ? '-' : ''}R\$ $buf,${two(cents % 100)}';
}

String fmtKg(double? v) {
  if (v == null || v == 0) return '';
  final s = v == v.roundToDouble()
      ? v.toStringAsFixed(0)
      : v.toStringAsFixed(1).replaceAll('.', ',');
  return '$s kg';
}

String fmtQty(double? v) {
  if (v == null) return '';
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  return v.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '').replaceAll('.', ',');
}

const weekdays = ['Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado', 'Domingo'];

String docLabel(String sourceType, {int? orderId, int? budgetId, int? nfeNumber}) {
  final parts = <String>[];
  if (orderId != null) parts.add('Pedido $orderId');
  if (budgetId != null) parts.add('Orçamento $budgetId');
  if (nfeNumber != null) parts.add('NF $nfeNumber');
  if (parts.isEmpty) return sourceType == 'AVULSO' ? 'Avulso' : sourceType;
  return parts.join(' · ');
}

class Trip {
  final int id;
  final DateTime? date;
  final String? name;
  final String status; // PLANEJADA, EM_ROTA, CONCLUIDA, CANCELADA
  final int? driverId;
  final String? driverName;
  final int? vehicleId;
  final String? vehiclePlate;
  final String? vehicleDescription;
  final int? startKm;
  final int? endKm;
  final DateTime? departedAt;
  final DateTime? finishedAt;
  final int stopsTotal;
  final int stopsPending;
  final int stopsDone;
  final int stopsFailed;
  final double totalWeight;
  final List<Stop> stops;

  Trip({
    required this.id,
    this.date,
    this.name,
    required this.status,
    this.driverId,
    this.driverName,
    this.vehicleId,
    this.vehiclePlate,
    this.vehicleDescription,
    this.startKm,
    this.endKm,
    this.departedAt,
    this.finishedAt,
    this.stopsTotal = 0,
    this.stopsPending = 0,
    this.stopsDone = 0,
    this.stopsFailed = 0,
    this.totalWeight = 0,
    this.stops = const [],
  });

  factory Trip.fromJson(Map<String, dynamic> j) => Trip(
        id: toInt(j['trip_id']) ?? 0,
        date: DateTime.tryParse(str(j['trip_date']) ?? ''),
        name: str(j['name']),
        status: str(j['status']) ?? 'PLANEJADA',
        driverId: toInt(j['driver_id']),
        driverName: str(j['driver_name']),
        vehicleId: toInt(j['vehicle_id']),
        vehiclePlate: str(j['vehicle_plate']),
        vehicleDescription: str(j['vehicle_description']),
        startKm: toInt(j['start_km']),
        endKm: toInt(j['end_km']),
        departedAt: toDate(j['departed_at']),
        finishedAt: toDate(j['finished_at']),
        stopsTotal: toInt(j['stops_total']) ?? 0,
        stopsPending: toInt(j['stops_pending']) ?? 0,
        stopsDone: toInt(j['stops_done']) ?? 0,
        stopsFailed: toInt(j['stops_failed']) ?? 0,
        totalWeight: toDouble(j['total_weight']) ?? 0,
        stops: (j['stops'] is List ? j['stops'] as List : const [])
            .whereType<Map>()
            .map((e) => Stop.fromJson(e.cast<String, dynamic>()))
            .toList(),
      );

  String get title => name ?? 'Rota #$id';

  String get vehicleLabel =>
      [vehicleDescription, vehiclePlate].whereType<String>().join(' ');

  bool get editable => status == 'PLANEJADA' || status == 'EM_ROTA';

  /// Paradas ativas (sem as canceladas), na ordem de entrega.
  List<Stop> get activeStops =>
      stops.where((s) => s.status != 'CANCELADA').toList();
}

class Stop {
  final int id;
  final int tripId;
  final int order;
  final String movementType;
  final String sourceType;
  final int? orderId;
  final int? budgetId;
  final int? invoiceId;
  final int? nfeNumber;
  final String recipientName;
  final String? taxId;
  final String? phone;
  final String? address;
  final String? neighborhood;
  final String? city;
  final String? state;
  final String? postalCode;
  final int? volumes;
  final double? grossWeight;
  final double? amount;
  final String status; // PENDENTE, CONCLUIDA, FALHOU, CANCELADA
  final String? receivedBy;
  final String? receiverDocument;
  final String? failureReason;
  final DateTime? completedAt;
  final String? notes;
  final bool hasSignature;
  final bool hasPhoto;

  Stop({
    required this.id,
    required this.tripId,
    required this.order,
    this.movementType = 'ENTREGA',
    this.sourceType = 'AVULSO',
    this.orderId,
    this.budgetId,
    this.invoiceId,
    this.nfeNumber,
    required this.recipientName,
    this.taxId,
    this.phone,
    this.address,
    this.neighborhood,
    this.city,
    this.state,
    this.postalCode,
    this.volumes,
    this.grossWeight,
    this.amount,
    this.status = 'PENDENTE',
    this.receivedBy,
    this.receiverDocument,
    this.failureReason,
    this.completedAt,
    this.notes,
    this.hasSignature = false,
    this.hasPhoto = false,
  });

  factory Stop.fromJson(Map<String, dynamic> j) => Stop(
        id: toInt(j['stop_id']) ?? 0,
        tripId: toInt(j['trip_id']) ?? 0,
        order: toInt(j['stop_order']) ?? 0,
        movementType: str(j['movement_type']) ?? 'ENTREGA',
        sourceType: str(j['source_type']) ?? 'AVULSO',
        orderId: toInt(j['order_id']),
        budgetId: toInt(j['budget_id']),
        invoiceId: toInt(j['invoice_id']),
        nfeNumber: toInt(j['nfe_number']),
        recipientName: str(j['recipient_name']) ?? '(sem nome)',
        taxId: str(j['tax_id']),
        phone: str(j['contact_phone']),
        address: str(j['address']),
        neighborhood: str(j['neighborhood']),
        city: str(j['city']),
        state: str(j['state']),
        postalCode: str(j['postal_code']),
        volumes: toInt(j['volumes']),
        grossWeight: toDouble(j['gross_weight']),
        amount: toDouble(j['document_amount']),
        status: str(j['status']) ?? 'PENDENTE',
        receivedBy: str(j['received_by']),
        receiverDocument: str(j['receiver_document']),
        failureReason: str(j['failure_reason']),
        completedAt: toDate(j['completed_at']),
        notes: str(j['notes']),
        hasSignature: j['has_signature'] == true,
        hasPhoto: j['has_photo'] == true,
      );

  String get docs => docLabel(sourceType,
      orderId: orderId, budgetId: budgetId, nfeNumber: nfeNumber);

  String get streetLine =>
      [address, neighborhood].whereType<String>().join(' – ');

  String get cityLine {
    final c = [city, state].whereType<String>().join('/');
    return [c, postalCode].where((e) => e != null && e.isNotEmpty).join(' · ');
  }

  /// Endereço completo para o Google Maps / Waze.
  String get mapsQuery => [
        address,
        neighborhood,
        [city, state].whereType<String>().join(' - '),
        postalCode,
      ].where((e) => e != null && e.trim().isNotEmpty).join(', ');

  bool get isPending => status == 'PENDENTE';
}

class StopItem {
  final String? code;
  final String description;
  final String? unit;
  final double? quantity;

  StopItem({this.code, required this.description, this.unit, this.quantity});

  factory StopItem.fromJson(Map<String, dynamic> j) => StopItem(
        code: str(j['product_code']),
        description: str(j['description']) ?? str(j['product_code']) ?? '',
        unit: str(j['unit_code']),
        quantity: toDouble(j['quantity']),
      );
}

/// Documento disponível para virar parada (GET /sources).
class Source {
  final String sourceType; // PEDIDO, ORCAMENTO, NFE
  final int sourceId;
  final int? docNumber;
  final int? orderId;
  final int? budgetId;
  final int? nfeNumber;
  final String recipientName;
  final String? neighborhood;
  final String? city;
  final double? grossWeight;
  final double? amount;
  final DateTime? issueDate;

  Source({
    required this.sourceType,
    required this.sourceId,
    this.docNumber,
    this.orderId,
    this.budgetId,
    this.nfeNumber,
    required this.recipientName,
    this.neighborhood,
    this.city,
    this.grossWeight,
    this.amount,
    this.issueDate,
  });

  factory Source.fromJson(Map<String, dynamic> j) => Source(
        sourceType: str(j['source_type']) ?? 'PEDIDO',
        sourceId: toInt(j['source_id']) ?? 0,
        docNumber: toInt(j['doc_number']),
        orderId: toInt(j['order_id']),
        budgetId: toInt(j['budget_id']),
        nfeNumber: toInt(j['nfe_number']),
        recipientName: str(j['recipient_name']) ?? '(sem nome)',
        neighborhood: str(j['neighborhood']),
        city: str(j['city']),
        grossWeight: toDouble(j['gross_weight']),
        amount: toDouble(j['document_amount']),
        issueDate: DateTime.tryParse(str(j['issue_date']) ?? ''),
      );

  String get key => '$sourceType:$sourceId';

  String get docs => switch (sourceType) {
        'PEDIDO' => 'Pedido $sourceId',
        'ORCAMENTO' => 'Orçamento $sourceId',
        _ => docLabel(sourceType,
            orderId: orderId, budgetId: budgetId, nfeNumber: nfeNumber),
      };

  String get place => [neighborhood, city].whereType<String>().join(' · ');
}

class Driver {
  final int id;
  final String name;
  Driver({required this.id, required this.name});
  factory Driver.fromJson(Map<String, dynamic> j) => Driver(
        id: toInt(j['driver_id']) ?? 0,
        name: str(j['full_name']) ?? 'Motorista ${j['driver_id']}',
      );
}

class Vehicle {
  final int id;
  final String plate;
  final String description;
  Vehicle({required this.id, required this.plate, required this.description});
  factory Vehicle.fromJson(Map<String, dynamic> j) => Vehicle(
        id: toInt(j['vehicle_id']) ?? 0,
        plate: str(j['plate']) ?? '',
        description: str(j['description']) ?? '',
      );
  String get label => '$description $plate'.trim();
}

class GpsFix {
  final double latitude;
  final double longitude;
  final double? accuracy;
  GpsFix(this.latitude, this.longitude, [this.accuracy]);
}

/// Link do Google Maps com todas as paradas pendentes (até 9 intermediárias,
/// limite do link público; o resto fica para o próximo trecho).
Uri googleMapsRoute(List<Stop> pending) {
  final list = pending.take(10).toList();
  final dest = list.last.mapsQuery;
  final waypoints = list.sublist(0, list.length - 1).map((s) => s.mapsQuery);
  return Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': dest,
    if (waypoints.isNotEmpty) 'waypoints': waypoints.join('|'),
    'travelmode': 'driving',
  });
}
