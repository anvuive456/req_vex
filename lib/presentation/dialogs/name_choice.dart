import '../../domain/request_collection.dart';

class NameChoice {
  const NameChoice(this.name, this.destination, this.newCollection);

  final String name;
  final RequestCollection? destination;
  final String? newCollection;
}
