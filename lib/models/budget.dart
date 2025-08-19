import 'package:intl/intl.dart';

enum BudgetPeriod { daily, weekly, monthly }

class Budget {
  final int? id;
  final String name;
  final double amount;
  final BudgetPeriod period;
  final DateTime startDate;
  final DateTime endDate;
  final List<String> categories;
  final bool isActive;
  final double spentAmount;

  Budget({
    this.id,
    required this.name,
    required this.amount,
    required this.period,
    required this.startDate,
    required this.endDate,
    this.categories = const [],
    this.isActive = true,
    this.spentAmount = 0.0,
  });

  // Convert to Map for database storage
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'amount': amount,
      'period': period.name,
      'start_date': startDate.millisecondsSinceEpoch,
      'end_date': endDate.millisecondsSinceEpoch,
      'categories': categories.join(','),
      'is_active': isActive ? 1 : 0,
      'spent_amount': spentAmount,
    };
  }

  // Create from Map (from database)
  factory Budget.fromMap(Map<String, dynamic> map) {
    return Budget(
      id: map['id']?.toInt(),
      name: map['name'] ?? '',
      amount: map['amount']?.toDouble() ?? 0.0,
      period: BudgetPeriod.values.firstWhere(
        (e) => e.name == map['period'],
        orElse: () => BudgetPeriod.monthly,
      ),
      startDate: DateTime.fromMillisecondsSinceEpoch(map['start_date'] ?? 0),
      endDate: DateTime.fromMillisecondsSinceEpoch(map['end_date'] ?? 0),
      categories: map['categories'] != null && map['categories'].isNotEmpty
          ? map['categories'].split(',')
          : [],
      isActive: map['is_active'] == 1,
      spentAmount: map['spent_amount']?.toDouble() ?? 0.0,
    );
  }

  // Copy with modifications
  Budget copyWith({
    int? id,
    String? name,
    double? amount,
    BudgetPeriod? period,
    DateTime? startDate,
    DateTime? endDate,
    List<String>? categories,
    bool? isActive,
    double? spentAmount,
  }) {
    return Budget(
      id: id ?? this.id,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      period: period ?? this.period,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      categories: categories ?? this.categories,
      isActive: isActive ?? this.isActive,
      spentAmount: spentAmount ?? this.spentAmount,
    );
  }

  // Formatting helpers
  String get formattedAmount {
    final formatter = NumberFormat('#,##0.00');
    return 'KSh ${formatter.format(amount)}';
  }

  String get formattedSpentAmount {
    final formatter = NumberFormat('#,##0.00');
    return 'KSh ${formatter.format(spentAmount)}';
  }

  String get formattedRemainingAmount {
    final formatter = NumberFormat('#,##0.00');
    return 'KSh ${formatter.format(remainingAmount)}';
  }

  String get formattedDateRange {
    final dateFormat = DateFormat('dd MMM yyyy');
    return '${dateFormat.format(startDate)} - ${dateFormat.format(endDate)}';
  }

  String get periodText {
    switch (period) {
      case BudgetPeriod.daily:
        return 'Daily';
      case BudgetPeriod.weekly:
        return 'Weekly';
      case BudgetPeriod.monthly:
        return 'Monthly';
    }
  }

  // Calculated properties
  double get remainingAmount => amount - spentAmount;
  
  double get spentPercentage {
    if (amount <= 0) return 0.0;
    return (spentAmount / amount).clamp(0.0, 1.0);
  }

  bool get isOverBudget => spentAmount > amount;
  
  bool get isNearLimit => spentPercentage >= 0.8; // 80% threshold
  
  int get daysRemaining {
    final now = DateTime.now();
    if (now.isAfter(endDate)) return 0;
    return endDate.difference(now).inDays;
  }

  int get totalDays => endDate.difference(startDate).inDays;
  
  double get dailyBudget {
    if (totalDays <= 0) return amount;
    return amount / totalDays;
  }

  double get averageDailySpending {
    final now = DateTime.now();
    final daysPassed = now.difference(startDate).inDays + 1;
    if (daysPassed <= 0) return 0.0;
    return spentAmount / daysPassed;
  }

  // Budget status
  BudgetStatus get status {
    final now = DateTime.now();
    
    if (now.isBefore(startDate)) {
      return BudgetStatus.upcoming;
    } else if (now.isAfter(endDate)) {
      return BudgetStatus.expired;
    } else if (isOverBudget) {
      return BudgetStatus.overBudget;
    } else if (isNearLimit) {
      return BudgetStatus.nearLimit;
    } else {
      return BudgetStatus.onTrack;
    }
  }

  String get statusText {
    switch (status) {
      case BudgetStatus.upcoming:
        return 'Upcoming';
      case BudgetStatus.onTrack:
        return 'On Track';
      case BudgetStatus.nearLimit:
        return 'Near Limit';
      case BudgetStatus.overBudget:
        return 'Over Budget';
      case BudgetStatus.expired:
        return 'Expired';
    }
  }

  // Create default budgets
  static Budget createMonthlyBudget(double amount, {List<String>? categories}) {
    final now = DateTime.now();
    final startDate = DateTime(now.year, now.month, 1);
    final endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
    
    return Budget(
      name: 'Monthly Budget - ${DateFormat('MMM yyyy').format(now)}',
      amount: amount,
      period: BudgetPeriod.monthly,
      startDate: startDate,
      endDate: endDate,
      categories: categories ?? [],
    );
  }

  static Budget createWeeklyBudget(double amount, {List<String>? categories}) {
    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final startDate = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
    final endDate = startDate.add(Duration(days: 6, hours: 23, minutes: 59, seconds: 59));
    
    return Budget(
      name: 'Weekly Budget - Week of ${DateFormat('dd MMM').format(startDate)}',
      amount: amount,
      period: BudgetPeriod.weekly,
      startDate: startDate,
      endDate: endDate,
      categories: categories ?? [],
    );
  }

  static Budget createDailyBudget(double amount, {List<String>? categories}) {
    final now = DateTime.now();
    final startDate = DateTime(now.year, now.month, now.day);
    final endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
    
    return Budget(
      name: 'Daily Budget - ${DateFormat('dd MMM yyyy').format(now)}',
      amount: amount,
      period: BudgetPeriod.daily,
      startDate: startDate,
      endDate: endDate,
      categories: categories ?? [],
    );
  }

  @override
  String toString() {
    return 'Budget(id: $id, name: $name, amount: $amount, period: $period, spent: $spentAmount)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is Budget &&
        other.id == id &&
        other.name == name &&
        other.amount == amount &&
        other.period == period &&
        other.startDate == startDate &&
        other.endDate == endDate &&
        other.isActive == isActive &&
        other.spentAmount == spentAmount;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        name.hashCode ^
        amount.hashCode ^
        period.hashCode ^
        startDate.hashCode ^
        endDate.hashCode ^
        isActive.hashCode ^
        spentAmount.hashCode;
  }
}

enum BudgetStatus {
  upcoming,
  onTrack,
  nearLimit,
  overBudget,
  expired,
}