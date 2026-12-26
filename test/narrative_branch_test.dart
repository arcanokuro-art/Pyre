import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/models/models.dart';
import 'package:pyre/screens/narrative_simulation_screen.dart';

void main() {
  test('las variantes de conversación aíslan las ramas narrativas', () {
    final message = Message(id: 'm', kind: MessageKind.char, variants: ['A', 'B']);
    final first = narrativeBranchId([message]);
    message.selectedVariant = 1;
    final second = narrativeBranchId([message]);
    expect(first, isNot(second));
    message.selectedVariant = 0;
    expect(narrativeBranchId([message]), first);
    expect(narrativeBranchId([]), 'principal');
  });

  test('los mensajes sin variantes no cambian la rama', () {
    final messages = [Message(id: 'a', kind: MessageKind.user, variants: ['Hola'])];
    expect(narrativeBranchId(messages), 'principal');
  });
}
