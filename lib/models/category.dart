import 'package:intl/intl.dart';

class Category {
  final int? id;
  final String name;
  final String icon;
  final double allocatedAmount;
  final double spentAmount;
  final String color; // Hex color code
  final bool isActive;

  Category({
    this.id,
    required this.name,
    this.icon = '📝',
    this.allocatedAmount = 0.0,
    this.spentAmount = 0.0,
    this.color = '#2196F3',
    this.isActive = true,
  });

  // Convert to Map for database storage
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'icon': icon,
      'allocated_amount': allocatedAmount,
      'spent_amount': spentAmount,
      'color': color,
      'is_active': isActive ? 1 : 0,
    };
  }

  // Create from Map (from database)
  factory Category.fromMap(Map<String, dynamic> map) {
    return Category(
      id: map['id']?.toInt(),
      name: map['name'] ?? '',
      icon: map['icon'] ?? '📝',
      allocatedAmount: map['allocated_amount']?.toDouble() ?? 0.0,
      spentAmount: map['spent_amount']?.toDouble() ?? 0.0,
      color: map['color'] ?? '#2196F3',
      isActive: map['is_active'] == 1,
    );
  }

  // Copy with modifications
  Category copyWith({
    int? id,
    String? name,
    String? icon,
    double? allocatedAmount,
    double? spentAmount,
    String? color,
    bool? isActive,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      allocatedAmount: allocatedAmount ?? this.allocatedAmount,
      spentAmount: spentAmount ?? this.spentAmount,
      color: color ?? this.color,
      isActive: isActive ?? this.isActive,
    );
  }

  // Formatting helpers
  String get formattedAllocatedAmount {
    final formatter = NumberFormat('#,##0.00');
    return 'KSh ${formatter.format(allocatedAmount)}';
  }

  String get formattedSpentAmount {
    final formatter = NumberFormat('#,##0.00');
    return 'KSh ${formatter.format(spentAmount)}';
  }

  String get formattedRemainingAmount {
    final formatter = NumberFormat('#,##0.00');
    return 'KSh ${formatter.format(remainingAmount)}';
  }

  // Calculated properties
  double get remainingAmount => allocatedAmount - spentAmount;
  
  double get spentPercentage {
    if (allocatedAmount <= 0) return 0.0;
    return (spentAmount / allocatedAmount).clamp(0.0, 1.0);
  }

  bool get isOverBudget => spentAmount > allocatedAmount;
  
  bool get isNearLimit => spentPercentage >= 0.8; // 80% threshold

  // Category status
  CategoryStatus get status {
    if (isOverBudget) {
      return CategoryStatus.overBudget;
    } else if (isNearLimit) {
      return CategoryStatus.nearLimit;
    } else {
      return CategoryStatus.onTrack;
    }
  }

  String get statusText {
    switch (status) {
      case CategoryStatus.onTrack:
        return 'On Track';
      case CategoryStatus.nearLimit:
        return 'Near Limit';
      case CategoryStatus.overBudget:
        return 'Over Budget';
    }
  }

  // Predefined categories with icons and colors
  static List<Category> getDefaultCategories() {
    return [
      Category(
        name: 'Groceries',
        icon: '🛒',
        color: '#4CAF50',
      ),
      Category(
        name: 'Transport',
        icon: '🚗',
        color: '#2196F3',
      ),
      Category(
        name: 'Food & Dining',
        icon: '🍽️',
        color: '#FF9800',
      ),
      Category(
        name: 'Utilities',
        icon: '⚡',
        color: '#FFC107',
      ),
      Category(
        name: 'Communication',
        icon: '📱',
        color: '#9C27B0',
      ),
      Category(
        name: 'Education',
        icon: '📚',
        color: '#3F51B5',
      ),
      Category(
        name: 'Healthcare',
        icon: '🏥',
        color: '#F44336',
      ),
      Category(
        name: 'Shopping',
        icon: '🛍️',
        color: '#E91E63',
      ),
      Category(
        name: 'Bills/Payments',
        icon: '🧾',
        color: '#607D8B',
      ),
      Category(
        name: 'Money Transfer',
        icon: '💸',
        color: '#795548',
      ),
      Category(
        name: 'ATM/Cash',
        icon: '💰',
        color: '#FF5722',
      ),
      Category(
        name: 'Entertainment',
        icon: '🎬',
        color: '#673AB7',
      ),
      Category(
        name: 'Others',
        icon: '📝',
        color: '#9E9E9E',
      ),
    ];
  }

  // Get category by name from defaults
  static Category? getDefaultCategory(String name) {
    try {
      return getDefaultCategories().firstWhere(
        (category) => category.name.toLowerCase() == name.toLowerCase(),
      );
    } catch (e) {
      return null;
    }
  }

  // Suggest category color based on name
  static String suggestColor(String categoryName) {
    final defaultCategory = getDefaultCategory(categoryName);
    return defaultCategory?.color ?? '#2196F3';
  }

  // Suggest category icon based on name
  static String suggestIcon(String categoryName) {
    final defaultCategory = getDefaultCategory(categoryName);
    return defaultCategory?.icon ?? '📝';
  }

  @override
  String toString() {
    return 'Category(id: $id, name: $name, allocated: $allocatedAmount, spent: $spentAmount)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is Category &&
        other.id == id &&
        other.name == name &&
        other.icon == icon &&
        other.allocatedAmount == allocatedAmount &&
        other.spentAmount == spentAmount &&
        other.color == color &&
        other.isActive == isActive;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        name.hashCode ^
        icon.hashCode ^
        allocatedAmount.hashCode ^
        spentAmount.hashCode ^
        color.hashCode ^
        isActive.hashCode;
  }
}

enum CategoryStatus {
  onTrack,
  nearLimit,
  overBudget,
}