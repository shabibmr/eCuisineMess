import 'package:equatable/equatable.dart';

class ItemImportError extends Equatable {
  const ItemImportError({required this.row, required this.message});

  final int row;
  final String message;

  @override
  List<Object?> get props => [row, message];
}

class ItemImportResult extends Equatable {
  const ItemImportResult({
    required this.created,
    required this.updated,
    required this.message,
    this.errors = const [],
  });

  final int created;
  final int updated;
  final String message;
  final List<ItemImportError> errors;

  @override
  List<Object?> get props => [created, updated, message, errors];
}
