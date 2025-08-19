import 'package:intl/intl.dart';
import '../services/mpesa_parser.dart';

enum TransactionType { income, expense }

class MpesaTransaction {
  final int? id;
  final double amount;
  final TransactionType type;
  final MpesaTransactionType mpesaType;
  final String description;
  final DateTime date;
  final String reference;
  final double balance;
  final String category;
  final String? subType;
  final String? recipientNumber;

  MpesaTransaction({
    this.id,
    required this.amount,
    required this.type,
    required this.mpesaType,
    required this.description,
    required this.date,
    this.reference = '',
    this.balance = 0.0,
    this.category = 'Others',
    this.subType,
    this.recipientNumber,
  });

  // Convert to Map for database storage
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'amount': amount,
      'type': type.name,
      'mpesa_type': mpesaType.name,
      'description': description,
      'date': date.millisecondsSinceEpoch,
      'reference': reference,
      'balance': balance,
      'category': category,
    };
  }

  // Create from Map (from database)
  factory MpesaTransaction.fromMap(Map<String, dynamic> map) {
    return MpesaTransaction(
      id: map['id']?.toInt(),
      amount: map['amount']?.toDouble() ?? 0.0,
      type: TransactionType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => TransactionType.expense,
      ),
      mpesaType: MpesaTransactionType.values.firstWhere(
        (e) => e.name == map['mpesa_type'],
        orElse: () => MpesaTransactionType.unknown,
      ),
      description: map['description'] ?? '',
      date: DateTime.fromMillisecondsSinceEpoch(map['date'] ?? 0),
      reference: map['reference'] ?? '',
      balance: map['balance']?.toDouble() ?? 0.0,
      category: map['category'] ?? 'Others',
      subType: null,
      recipientNumber: null,
    );
  }

  // Copy with modifications
  MpesaTransaction copyWith({
    int? id,
    double? amount,
    TransactionType? type,
    MpesaTransactionType? mpesaType,
    String? description,
    DateTime? date,
    String? reference,
    double? balance,
    String? category,
    String? subType,
    String? recipientNumber,
  }) {
    return MpesaTransaction(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      mpesaType: mpesaType ?? this.mpesaType,
      description: description ?? this.description,
      date: date ?? this.date,
      reference: reference ?? this.reference,
      balance: balance ?? this.balance,
      category: category ?? this.category,
      subType: subType ?? this.subType,
      recipientNumber: recipientNumber ?? this.recipientNumber,
    );
  }

  // Formatting helpers
  String get formattedAmount {
    final formatter = NumberFormat('#,##0.00');
    return 'KSh ${formatter.format(amount)}';
  }

  String get formattedBalance {
    final formatter = NumberFormat('#,##0.00');
    return 'KSh ${formatter.format(balance)}';
  }

  String get formattedDate {
    return DateFormat('dd/MM/yyyy HH:mm').format(date);
  }

  String get shortDate {
    return DateFormat('dd MMM').format(date);
  }

  // Get transaction icon based on type
  String get icon {
    switch (mpesaType) {
      case MpesaTransactionType.sent:
        return '📤';
      case MpesaTransactionType.received:
        return '📥';
      case MpesaTransactionType.withdrawal:
        return '💰';
      case MpesaTransactionType.payment:
        return '💳';
      case MpesaTransactionType.paybill:
        return '🧾';
      case MpesaTransactionType.buygoods:
        return '🛒';
      case MpesaTransactionType.airtimePurchase:
        return '📞';
      case MpesaTransactionType.bundlePurchase:
        return '📶';
      case MpesaTransactionType.fuliza:
        return '🏦';
      default:
        return '💸';
    }
  }

  // Get category icon
  String get categoryIcon {
    switch (category.toLowerCase()) {
      case 'groceries':
        return '🛒';
      case 'transport':
        return '🚗';
      case 'food & dining':
        return '🍽️';
      case 'utilities':
        return '⚡';
      case 'communication':
        return '📱';
      case 'data & airtime':
        return '📶';
      case 'education':
        return '📚';
      case 'healthcare':
        return '🏥';
      case 'shopping':
        return '🛍️';
      case 'bills/payments':
        return '🧾';
      case 'money transfer':
        return '💸';
      case 'atm/cash':
        return '💰';
      default:
        return '📝';
    }
  }

  @override
  String toString() {
    return 'MpesaTransaction(id: $id, amount: $amount, type: $type, description: $description, date: $date)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is MpesaTransaction &&
        other.id == id &&
        other.amount == amount &&
        other.type == type &&
        other.mpesaType == mpesaType &&
        other.description == description &&
        other.date == date &&
        other.reference == reference &&
        other.balance == balance &&
        other.category == category &&
        other.subType == subType &&
        other.recipientNumber == recipientNumber;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        amount.hashCode ^
        type.hashCode ^
        mpesaType.hashCode ^
        description.hashCode ^
        date.hashCode ^
        reference.hashCode ^
        balance.hashCode ^
        category.hashCode ^
        subType.hashCode ^
        recipientNumber.hashCode;
  }
}