import 'package:flutter_test/flutter_test.dart';
import 'package:boccia_coaching_app/data/models/bank_exercise.dart';

void main() {
  test('ejercicio del banco: lectura, búsqueda y guardado', () {
    final e = BankExercise.fromJson({
      'id': 'x1',
      'componentKey': '2x1',
      'componentName': '2x1',
      'code': 'APM',
      'name': 'Aproximación – bola montada',
      'objective': 'Encadenar dos lanzamientos',
      'method': 'brasil',
      'modalities': ['pares'],
      'categories': ['BC3'],
      'level': 'avanzado',
      'throwsPerSet': 10,
      'goalMode': 'volumen',
      'minHitsPerSet': 6,
      'modality': 'pares',
      'box': 2,
      'jackX': 300,
      'jackY': 500,
      'visibility': 'equipo',
      'isMine': true,
    });
    expect(e.methodLabel, 'Brasil');
    expect(e.levelLabel, 'Avanzado');
    expect(e.suggestedThrows, 20); // 2x1 sin valor por defecto: 20
    expect(e.setup.box, 2);
    expect(e.searchText.contains('aproximacion'), isTrue);
    final json = e.toSaveJson();
    expect(json['jackY'], 500);
    expect(json['visibility'], 'equipo');
    expect(json['minHitsPerSet'], 6);
  });
}
