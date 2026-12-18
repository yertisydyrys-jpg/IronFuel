import 'package:equatable/equatable.dart';

enum OperationType { sale, purchase }

class StoreOperation extends Equatable {
  const StoreOperation({
    required this.id,
    required this.type,
    required this.productName,
    required this.category,
    required this.quantity,
    required this.amount,
    required this.date,
    required this.location,
    required this.comment,
  });

  final String id;
  final OperationType type;
  final String productName;
  final String category;
  final int quantity;
  final double amount;
  final DateTime date;
  final String location;
  final String comment;

  bool get isSale => type == OperationType.sale;

  StoreOperation copyWith({
    OperationType? type,
    String? productName,
    String? category,
    int? quantity,
    double? amount,
    DateTime? date,
    String? location,
    String? comment,
  }) {
    return StoreOperation(
      id: id,
      type: type ?? this.type,
      productName: productName ?? this.productName,
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      location: location ?? this.location,
      comment: comment ?? this.comment,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'productName': productName,
        'category': category,
        'quantity': quantity,
        'amount': amount,
        'date': date.toIso8601String(),
        'location': location,
        'comment': comment,
      };

  factory StoreOperation.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'sale';
    return StoreOperation(
      id: json['id'] as String? ?? '',
      type: typeName == 'purchase'
          ? OperationType.purchase
          : OperationType.sale,
      productName: json['productName'] as String? ?? '',
      category: json['category'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      location: json['location'] as String? ?? '',
      comment: json['comment'] as String? ?? '',
    );
  }

  @override
  List<Object?> get props => [
        id,
        type,
        productName,
        category,
        quantity,
        amount,
        date,
        location,
        comment,
      ];
}
