import 'package:flutter/widgets.dart';

import '../../domain/field.dart';
import '../../domain/request_data.dart';
import 'request_text_controller.dart';

class FieldEditor {
  FieldEditor([Field field = const Field('', '')])
    : name = TextEditingController(text: field.name),
      value = TextEditingController(text: field.value);

  FieldEditor.request([Field field = const Field('', '')])
    : name = RequestTextController(field.name),
      value = RequestTextController(field.value);

  final TextEditingController name;
  final TextEditingController value;

  Field get data => Field(name.text, value.text);

  void dispose() {
    name.dispose();
    value.dispose();
  }
}

class RequestBodyFieldEditor extends FieldEditor {
  RequestBodyFieldEditor([
    RequestBodyField super.field = const RequestBodyField('', ''),
  ]) : type = field.type,
       filePath = field.filePath,
       super.request();

  RequestBodyFieldType type;
  String filePath;

  @override
  RequestBodyField get data =>
      RequestBodyField(name.text, value.text, type: type, filePath: filePath);
}
