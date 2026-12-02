import 'package:flutter/widgets.dart';

import '../../domain/field.dart';
import '../../domain/request_data.dart';
import 'request_text_controller.dart';

class FieldEditor {
  FieldEditor([Field field = const Field('', '')])
    : enabled = field.enabled,
      name = TextEditingController(text: field.name),
      value = TextEditingController(text: field.value);

  FieldEditor.request([Field field = const Field('', '')])
    : enabled = field.enabled,
      name = RequestTextController(field.name),
      value = RequestTextController(field.value);

  bool enabled;
  bool get hasContent => name.text.isNotEmpty || value.text.isNotEmpty;
  final TextEditingController name;
  final TextEditingController value;

  Field get data => Field(name.text, value.text, enabled: enabled);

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
  bool get hasContent =>
      super.hasContent ||
      type == RequestBodyFieldType.file ||
      filePath.isNotEmpty;

  @override
  RequestBodyField get data => RequestBodyField(
    name.text,
    value.text,
    enabled: enabled,
    type: type,
    filePath: filePath,
  );
}
