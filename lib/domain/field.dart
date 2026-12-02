class Field {
  const Field(this.name, this.value, {this.enabled = true});

  final bool enabled;
  final String name;
  final String value;
}
