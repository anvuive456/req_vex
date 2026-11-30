import 'package:flutter/widgets.dart';

import '../../domain/field.dart';

class FieldEditor {
  FieldEditor([Field field = const Field('', '')])
    : name = TextEditingController(text: field.name),
      value = TextEditingController(text: field.value);

  final TextEditingController name;
  final TextEditingController value;

  Field get data => Field(name.text, value.text);

  void dispose() {
    name.dispose();
    value.dispose();
  }
}
