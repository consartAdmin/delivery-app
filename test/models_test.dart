import 'package:consart_entregas/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Trip.fromJson lê rota com paradas', () {
    final t = Trip.fromJson({
      'trip_id': 7,
      'trip_date': '2026-11-05',
      'name': 'Centro',
      'status': 'EM_ROTA',
      'stops_total': 2,
      'stops_done': 1,
      'total_weight': '48.500',
      'stops': [
        {
          'stop_id': 1, 'trip_id': 7, 'stop_order': 1, 'source_type': 'PEDIDO',
          'order_id': 1540, 'recipient_name': 'Restaurante', 'status': 'CONCLUIDA',
          'has_signature': true, 'document_amount': '1250.00',
        },
        {
          'stop_id': 2, 'trip_id': 7, 'stop_order': 2, 'source_type': 'NFE',
          'budget_id': 889, 'nfe_number': 4521, 'recipient_name': 'Mercado',
          'status': 'CANCELADA', 'address': 'Rua A, 1', 'city': 'Ribeirão Preto', 'state': 'SP',
        },
      ],
    });
    expect(t.title, 'Centro');
    expect(t.totalWeight, 48.5);
    expect(t.stops.first.hasSignature, isTrue);
    expect(t.stops.first.docs, 'Pedido 1540');
    expect(t.stops.last.docs, 'Orçamento 889 · NF 4521');
    expect(t.activeStops.length, 1);
    expect(t.stops.last.mapsQuery, 'Rua A, 1, Ribeirão Preto - SP');
  });

  test('formatos', () {
    expect(fmtMoney(1250), 'R\$ 1.250,00');
    expect(fmtMoney(1234567.5), 'R\$ 1.234.567,50');
    expect(fmtKg(48.5), '48,5 kg');
    expect(fmtQty(20), '20');
  });

  test('link do Google Maps usa paradas como waypoints', () {
    final stops = [
      for (var i = 1; i <= 3; i++)
        Stop(id: i, tripId: 1, order: i, recipientName: 'C$i', address: 'Rua $i', city: 'X'),
    ];
    final uri = googleMapsRoute(stops);
    expect(uri.queryParameters['destination'], 'Rua 3, X');
    expect(uri.queryParameters['waypoints'], 'Rua 1, X|Rua 2, X');
  });
}
