import '../database/database_helper.dart';
import '../models/budget.dart';
import '../models/transaction.dart';
import '../models/category.dart';

class BudgetService {
  final DatabaseHelper _db = DatabaseHelper();

  /// Calculate spending for a specific budget
  Future<double> calculateBudgetSpending(Budget budget) async {
    final transactions = await _db.getTransactions(
      type: TransactionType.expense,
      startDate: budget.startDate,
      endDate: budget.endDate,
    );

    double totalSpent = 0.0;

    for (var transaction in transactions) {
      // If budget has specific categories, only count those
      if (budget.categories.isEmpty || budget.categories.contains(transaction.category)) {
        totalSpent += transaction.amount;
      }
    }

    return totalSpent;
  }

  /// Get budget recommendations based on spending patterns
  Future<Map<String, dynamic>> getBudgetRecommendations() async {
    final now = DateTime.now();
    final lastMonth = DateTime(now.year, now.month - 1, 1);
    final endOfLastMonth = DateTime(now.year, now.month, 0);

    // Get last month's transactions
    final lastMonthTransactions = await _db.getTransactions(
      type: TransactionType.expense,
      startDate: lastMonth,
      endDate: endOfLastMonth,
    );

    // Calculate spending by category
    Map<String, double> categorySpending = {};
    double totalSpent = 0.0;

    for (var transaction in lastMonthTransactions) {
      categorySpending[transaction.category] = 
          (categorySpending[transaction.category] ?? 0.0) + transaction.amount;
      totalSpent += transaction.amount;
    }

    // Sort categories by spending
    var sortedCategories = categorySpending.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Calculate recommended budget (add 10% buffer)
    double recommendedBudget = totalSpent * 1.1;

    // Get category recommendations
    List<Map<String, dynamic>> categoryRecommendations = [];
    for (var entry in sortedCategories.take(5)) {
      categoryRecommendations.add({
        'category': entry.key,
        'lastMonthSpent': entry.value,
        'recommendedAmount': entry.value * 1.1,
        'percentage': (entry.value / totalSpent) * 100,
      });
    }

    return {
      'totalRecommendedBudget': recommendedBudget,
      'lastMonthTotal': totalSpent,
      'categoryRecommendations': categoryRecommendations,
      'averageDailySpending': totalSpent / lastMonth.day,
    };
  }

  /// Check for budget alerts and warnings
  Future<List<BudgetAlert>> checkBudgetAlerts() async {
    final activeBudgets = await _db.getBudgets(isActive: true);
    List<BudgetAlert> alerts = [];

    for (var budget in activeBudgets) {
      final spentAmount = await calculateBudgetSpending(budget);
      final spentPercentage = spentAmount / budget.amount;

      if (spentPercentage >= 1.0) {
        alerts.add(BudgetAlert(
          budgetId: budget.id!,
          budgetName: budget.name,
          type: AlertType.overBudget,
          message: 'You have exceeded your ${budget.name} by ${((spentPercentage - 1) * 100).toStringAsFixed(1)}%',
          amount: spentAmount - budget.amount,
        ));
      } else if (spentPercentage >= 0.8) {
        alerts.add(BudgetAlert(
          budgetId: budget.id!,
          budgetName: budget.name,
          type: AlertType.nearLimit,
          message: 'You have used ${(spentPercentage * 100).toStringAsFixed(1)}% of your ${budget.name}',
          amount: spentAmount,
        ));
      }

      // Check daily spending rate for monthly budgets
      if (budget.period == BudgetPeriod.monthly) {
        final now = DateTime.now();
        final daysPassed = now.difference(budget.startDate).inDays + 1;
        final daysRemaining = budget.endDate.difference(now).inDays;
        
        if (daysRemaining > 0) {
          final dailyBudget = budget.amount / budget.totalDays;
          final averageDailySpending = spentAmount / daysPassed;
          
          if (averageDailySpending > dailyBudget * 1.2) { // 20% over daily budget
            alerts.add(BudgetAlert(
              budgetId: budget.id!,
              budgetName: budget.name,
              type: AlertType.spendingTooFast,
              message: 'You\'re spending too fast! At this rate, you\'ll exceed your ${budget.name}',
              amount: averageDailySpending - dailyBudget,
            ));
          }
        }
      }
    }

    return alerts;
  }

  /// Get spending trends and insights
  Future<Map<String, dynamic>> getSpendingInsights({
    int days = 30,
  }) async {
    final now = DateTime.now();
    final startDate = now.subtract(Duration(days: days));
    
    final transactions = await _db.getTransactions(
      type: TransactionType.expense,
      startDate: startDate,
      endDate: now,
    );

    if (transactions.isEmpty) {
      return {
        'totalSpent': 0.0,
        'averageDailySpending': 0.0,
        'topCategories': <Map<String, dynamic>>[],
        'spendingTrend': 'stable',
        'insights': <String>[],
      };
    }

    // Calculate basic metrics
    double totalSpent = transactions.fold(0.0, (sum, t) => sum + t.amount);
    double averageDailySpending = totalSpent / days;

    // Group spending by category
    Map<String, double> categorySpending = {};
    Map<String, int> categoryCount = {};
    
    for (var transaction in transactions) {
      categorySpending[transaction.category] = 
          (categorySpending[transaction.category] ?? 0.0) + transaction.amount;
      categoryCount[transaction.category] = 
          (categoryCount[transaction.category] ?? 0) + 1;
    }

    // Get top spending categories
    var topCategories = categorySpending.entries
        .map((e) => {
              'category': e.key,
              'amount': e.value,
              'percentage': (e.value / totalSpent) * 100,
              'transactionCount': categoryCount[e.key] ?? 0,
            })
        .toList()
      ..sort((a, b) => (b['amount'] as double).compareTo(a['amount'] as double));

    // Calculate spending trend (compare first half vs second half)
    final midPoint = startDate.add(Duration(days: days ~/ 2));
    final firstHalfTransactions = transactions
        .where((t) => t.date.isBefore(midPoint))
        .toList();
    final secondHalfTransactions = transactions
        .where((t) => t.date.isAfter(midPoint))
        .toList();

    double firstHalfTotal = firstHalfTransactions.fold(0.0, (sum, t) => sum + t.amount);
    double secondHalfTotal = secondHalfTransactions.fold(0.0, (sum, t) => sum + t.amount);
    
    String spendingTrend;
    if (secondHalfTotal > firstHalfTotal * 1.1) {
      spendingTrend = 'increasing';
    } else if (secondHalfTotal < firstHalfTotal * 0.9) {
      spendingTrend = 'decreasing';
    } else {
      spendingTrend = 'stable';
    }

    // Generate insights
    List<String> insights = [];
    
    if (topCategories.isNotEmpty) {
      final topCategory = topCategories.first;
      insights.add(
        'Your biggest spending category is ${topCategory['category']} '
        'at ${(topCategory['percentage'] as double).toStringAsFixed(1)}% of total spending'
      );
    }

    if (spendingTrend == 'increasing') {
      insights.add('Your spending has increased in the recent period. Consider reviewing your budget.');
    } else if (spendingTrend == 'decreasing') {
      insights.add('Great job! Your spending has decreased recently.');
    }

    // Weekend vs weekday analysis
    double weekendSpending = 0.0;
    double weekdaySpending = 0.0;
    int weekendDays = 0;
    int weekdayDays = 0;

    for (var transaction in transactions) {
      if (transaction.date.weekday >= 6) { // Saturday = 6, Sunday = 7
        weekendSpending += transaction.amount;
        weekendDays++;
      } else {
        weekdaySpending += transaction.amount;
        weekdayDays++;
      }
    }

    if (weekendDays > 0 && weekdayDays > 0) {
      double avgWeekendSpending = weekendSpending / weekendDays;
      double avgWeekdaySpending = weekdaySpending / weekdayDays;
      
      if (avgWeekendSpending > avgWeekdaySpending * 1.3) {
        insights.add('You tend to spend more on weekends. Consider planning weekend activities within budget.');
      }
    }

    return {
      'totalSpent': totalSpent,
      'averageDailySpending': averageDailySpending,
      'topCategories': topCategories,
      'spendingTrend': spendingTrend,
      'insights': insights,
      'weekendVsWeekdaySpending': {
        'weekendAverage': weekendDays > 0 ? weekendSpending / weekendDays : 0.0,
        'weekdayAverage': weekdayDays > 0 ? weekdaySpending / weekdayDays : 0.0,
      },
    };
  }

  /// Create a smart budget based on spending patterns
  Future<Budget> createSmartBudget({
    required String name,
    required BudgetPeriod period,
    List<String>? categories,
  }) async {
    final recommendations = await getBudgetRecommendations();
    
    double recommendedAmount;
    DateTime startDate;
    DateTime endDate;
    
    final now = DateTime.now();
    
    switch (period) {
      case BudgetPeriod.daily:
        recommendedAmount = recommendations['averageDailySpending'] * 1.1;
        startDate = DateTime(now.year, now.month, now.day);
        endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
        break;
      case BudgetPeriod.weekly:
        recommendedAmount = recommendations['averageDailySpending'] * 7 * 1.1;
        final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
        startDate = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
        endDate = startDate.add(Duration(days: 6, hours: 23, minutes: 59, seconds: 59));
        break;
      case BudgetPeriod.monthly:
        recommendedAmount = recommendations['totalRecommendedBudget'];
        startDate = DateTime(now.year, now.month, 1);
        endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
        break;
    }

    return Budget(
      name: name,
      amount: recommendedAmount,
      period: period,
      startDate: startDate,
      endDate: endDate,
      categories: categories ?? [],
    );
  }

  /// Get budget performance summary
  Future<Map<String, dynamic>> getBudgetPerformance(Budget budget) async {
    final spentAmount = await calculateBudgetSpending(budget);
    final now = DateTime.now();
    
    // Calculate time-based metrics
    final totalDays = budget.endDate.difference(budget.startDate).inDays;
    final daysPassed = now.difference(budget.startDate).inDays + 1;
    final daysRemaining = budget.endDate.difference(now).inDays;
    final timeProgress = daysPassed / totalDays;
    
    // Calculate spending metrics
    final spentPercentage = spentAmount / budget.amount;
    final remainingAmount = budget.amount - spentAmount;
    final dailyBudget = budget.amount / totalDays;
    final averageDailySpending = spentAmount / daysPassed;
    
    // Determine performance status
    String performanceStatus;
    if (spentPercentage > 1.0) {
      performanceStatus = 'over_budget';
    } else if (spentPercentage > timeProgress * 1.2) {
      performanceStatus = 'spending_too_fast';
    } else if (spentPercentage < timeProgress * 0.8) {
      performanceStatus = 'under_spending';
    } else {
      performanceStatus = 'on_track';
    }
    
    // Calculate projected end amount
    double projectedEndAmount = spentAmount + (averageDailySpending * daysRemaining);
    
    return {
      'spentAmount': spentAmount,
      'spentPercentage': spentPercentage,
      'remainingAmount': remainingAmount,
      'timeProgress': timeProgress,
      'daysPassed': daysPassed,
      'daysRemaining': daysRemaining,
      'dailyBudget': dailyBudget,
      'averageDailySpending': averageDailySpending,
      'performanceStatus': performanceStatus,
      'projectedEndAmount': projectedEndAmount,
      'onTrackForBudget': projectedEndAmount <= budget.amount,
    };
  }
}

class BudgetAlert {
  final int budgetId;
  final String budgetName;
  final AlertType type;
  final String message;
  final double amount;
  final DateTime createdAt;

  BudgetAlert({
    required this.budgetId,
    required this.budgetName,
    required this.type,
    required this.message,
    required this.amount,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'budgetId': budgetId,
      'budgetName': budgetName,
      'type': type.name,
      'message': message,
      'amount': amount,
      'createdAt': createdAt.millisecondsSinceEpoch,
    };
  }

  factory BudgetAlert.fromMap(Map<String, dynamic> map) {
    return BudgetAlert(
      budgetId: map['budgetId']?.toInt() ?? 0,
      budgetName: map['budgetName'] ?? '',
      type: AlertType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => AlertType.nearLimit,
      ),
      message: map['message'] ?? '',
      amount: map['amount']?.toDouble() ?? 0.0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] ?? 0),
    );
  }
}

enum AlertType {
  overBudget,
  nearLimit,
  spendingTooFast,
}