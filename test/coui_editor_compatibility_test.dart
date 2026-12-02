import 'package:extended_text_field/extended_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the upgraded editor supports Chinese composing and committed text', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ExtendedTextField(controller: controller)),
    ));
    await tester.tap(find.byType(ExtendedTextField));
    await tester.pump();
    tester.testTextInput.updateEditingValue(const TextEditingValue(
      text: '你好',
      selection: TextSelection.collapsed(offset: 2),
      composing: TextRange(start: 0, end: 2),
    ));
    await tester.pump();
    expect(controller.value.composing, const TextRange(start: 0, end: 2));
    tester.testTextInput.updateEditingValue(const TextEditingValue(
      text: '你好 @alice #2',
      selection: TextSelection.collapsed(offset: 12),
    ));
    await tester.pump();
    expect(controller.text, '你好 @alice #2');
    expect(controller.value.composing, TextRange.empty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
