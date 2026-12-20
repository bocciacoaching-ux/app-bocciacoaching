import 'package:boccia_coaching_app/data/models/bank_exercise.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bloque propio y del Modelo COA', () {
    final b = BankBlock.fromJson({'id': 'g1', 'key': 'blk-1a2b3c4d', 'name': 'Fuerza explosiva', 'isCustom': true, 'exercises': 3});
    expect(b.isCustom, isTrue);
    expect(b.exercises, 3);
    final coa = BankBlock.fromJson({'id': null, 'key': 'saremas', 'name': 'SAREMAS+'});
    expect(coa.id, isNull);
    expect(coa.isCustom, isFalse);
    expect(BankBlock.standard.map((x) => x.key), ['propulsion', 'saremas', '2x1', 'escenarios']);
  });

  test('cambiar de bloque conserva el resto del ejercicio', () {
    const e = BankExercise(
      id: 'x',
      componentKey: 'propulsion',
      componentName: 'Propulsión',
      code: 'ED',
      name: 'Escalera de distancias',
      defaultThrows: 36,
      isMine: true,
      playJson: '{}',
    );
    final moved = e.withBlock('blk-1a2b3c4d', 'Fuerza explosiva');
    expect(moved.componentKey, 'blk-1a2b3c4d');
    expect(moved.componentName, 'Fuerza explosiva');
    expect(moved.name, e.name);
    expect(moved.defaultThrows, 36);
    expect(moved.isMine, isTrue);
    expect(moved.playJson, '{}');
  });
}
