import 'package:flutter/foundation.dart';

/// A named, ordered list of symbols.
///
/// The order is part of the model because the user controls it by dragging,
/// and it has to survive a restart.
@immutable
class Watchlist {
  const Watchlist({required this.id, required this.name, required this.symbols});

  final String id;
  final String name;
  final List<String> symbols;

  bool get isEmpty => symbols.isEmpty;

  Watchlist copyWith({String? name, List<String>? symbols}) =>
      Watchlist(id: id, name: name ?? this.name, symbols: symbols ?? this.symbols);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'symbols': symbols};

  factory Watchlist.fromJson(Map<String, dynamic> json) => Watchlist(
    id: json['id'] as String,
    name: json['name'] as String,
    symbols: List<String>.from(json['symbols'] as List? ?? const []),
  );
}
