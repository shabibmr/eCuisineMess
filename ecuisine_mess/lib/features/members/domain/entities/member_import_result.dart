import 'package:equatable/equatable.dart';

class MemberImportError extends Equatable {
  const MemberImportError({required this.row, required this.message});

  final int row;
  final String message;

  @override
  List<Object?> get props => [row, message];
}

class MemberImportResult extends Equatable {
  const MemberImportResult({
    required this.created,
    required this.updated,
    required this.message,
    this.errors = const [],
  });

  final int created;
  final int updated;
  final String message;
  final List<MemberImportError> errors;

  @override
  List<Object?> get props => [created, updated, message, errors];
}
