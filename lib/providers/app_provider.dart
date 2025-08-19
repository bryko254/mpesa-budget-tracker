import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:another_telephony/telephony.dart';
import '../database/database_helper.dart';
import '../models/transaction.dart';
import '../models/budget.dart';
import '../models/category.dart' as AppCategory;
import '../services/sms_service.dart';
import '../services/mpesa_parser.dart';
import '../services/budget_service.dart';
import '../services/background_sms_service.dart';

class AppProvider with ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper();
  final SmsService _smsService = SmsService();
  final BudgetService _budgetService = BudgetService();
  final BackgroundSmsService _backgroundSmsService = BackgroundSmsService.instance;

  // State variables
  List<MpesaTransaction> _transactions = [];
  List<Budget> _budgets = [];
  List<AppCategory.Category> _categories = [];
  bool _isLoading = false;
  bool _hasSmsPermission = false;
  String? _error;
  ThemeMode _themeMode = ThemeMode.light;

  // Getters
  List<MpesaTransaction> get transactions => _transactions;
  List<Budget> get budgets => _budgets;
  List<AppCategory.Category> get categories => _categories;
  bool get isLoading => _isLoading;
  bool get hasSmsPermission => _hasSmsPermission;
  String? get error => _error;
  ThemeMode get themeMode => _themeMode;

  // Active budgets getter
  List<Budget> get activeBudgets => _budgets.where((b) => b.isActive).toList();

  // Recent transactions getter (last 10, sorted by date)
  List<MpesaTransaction> get recentTransactions {
    final sortedTransactions = List<MpesaTransaction>.from(_transactions);
    sortedTransactions.sort((a, b) => b.date.compareTo(a.date));
    return sortedTransactions.take(10).toList();
  }

  // Initialize app
  Future<void> initialize() async {
    _setLoading(true);
    try {
      await _checkSmsPermission();
      if (!_hasSmsPermission) {
        // Proactively request permissions on first init
        await requestSmsPermissions();
      }
      await loadData();
      // Full sync on first run or when there are no transactions
      await _syncSmsMessages(full: _transactions.isEmpty);
      
      // Start background SMS listener if permissions are granted
      if (_hasSmsPermission) {
        await startSmsListener();
      }
      
      _error = null;
    } catch (e) {
      _setError('Failed to initialize app: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Load all data from database
  Future<void> loadData() async {
    try {
      await Future.wait([
        _loadTransactions(),
        _loadBudgets(),
        _loadCategories(),
      ]);
    } catch (e) {
      _setError('Failed to load data: $e');
    }
  }

  // Load transactions from database
  Future<void> _loadTransactions({int limit = 100}) async {
    try {
      _transactions = await _db.getTransactions(limit: limit);
      notifyListeners();
    } catch (e) {
      print('Error loading transactions: $e');
    }
  }

  // Load budgets from database
  Future<void> _loadBudgets() async {
    try {
      _budgets = await _db.getBudgets();
      notifyListeners();
    } catch (e) {
      print('Error loading budgets: $e');
    }
  }

  // Load categories from database
  Future<void> _loadCategories() async {
    try {
      _categories = await _db.getCategories();
      notifyListeners();
    } catch (e) {
      print('Error loading categories: $e');
    }
  }

  // Check SMS permission
  Future<void> _checkSmsPermission() async {
    try {
      _hasSmsPermission = await _smsService.hasSmsPermissions();
      notifyListeners();
    } catch (e) {
      print('Error checking SMS permission: $e');
    }
  }

  // Request SMS permissions
  Future<bool> requestSmsPermissions() async {
    try {
      _setLoading(true);
      bool granted = await _smsService.requestSmsPermissions();
      _hasSmsPermission = granted;
      
      if (granted) {
        // Run a full sync after permissions are granted
        await _syncSmsMessages(full: true);
        await startSmsListener();
      }
      
      notifyListeners();
      return granted;
    } catch (e) {
      _setError('Failed to request SMS permissions: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Sync SMS messages with database
  Future<void> _syncSmsMessages({bool full = false}) async {
    if (!_hasSmsPermission) return;

    try {
      final smsMessages = full
          ? await _smsService.getMpesaMessages()
          : await _smsService.getRecentMpesaMessages();
      int newTransactions = 0;

      for (var smsMessage in smsMessages) {
        final mpesaTransactions = MpesaParser.parseMessage(smsMessage);
        for (var mpesaTransaction in mpesaTransactions) {
          final exists = await _db.transactionExists(
            reference: mpesaTransaction.reference,
            date: mpesaTransaction.date,
            amount: mpesaTransaction.amount,
            description: mpesaTransaction.description,
          );
          if (!exists) {
            try {
              await _db.insertTransaction(mpesaTransaction);
              newTransactions++;
            } catch (e) {
              print('Error inserting transaction: $e');
              // Continue with next transaction
            }
          }
        }
      }

      if (newTransactions > 0) {
        await _loadTransactions();
        await _loadCategories(); // Reload to update spent amounts
        await _loadBudgets(); // Reload to update spent amounts
      }

      print('Synced $newTransactions new transactions');
    } catch (e) {
      print('Error syncing SMS messages: $e');
    }
  }

  // Add new transaction manually
  Future<void> addTransaction(MpesaTransaction transaction) async {
    try {
      _setLoading(true);
      await _db.insertTransaction(transaction);
      await _loadTransactions();
      await _loadCategories(); // Update spent amounts
      await _loadBudgets(); // Update spent amounts
      _error = null;
    } catch (e) {
      _setError('Failed to add transaction: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Update transaction
  Future<void> updateTransaction(MpesaTransaction transaction) async {
    try {
      _setLoading(true);
      await _db.updateTransaction(transaction);
      await _loadTransactions();
      await _loadCategories();
      await _loadBudgets();
      _error = null;
    } catch (e) {
      _setError('Failed to update transaction: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Delete transaction
  Future<void> deleteTransaction(int transactionId) async {
    try {
      _setLoading(true);
      await _db.deleteTransaction(transactionId);
      await _loadTransactions();
      await _loadCategories();
      await _loadBudgets();
      _error = null;
    } catch (e) {
      _setError('Failed to delete transaction: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Add new budget
  Future<void> addBudget(Budget budget) async {
    try {
      _setLoading(true);
      await _db.insertBudget(budget);
      await _loadBudgets();
      _error = null;
    } catch (e) {
      _setError('Failed to add budget: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Update budget
  Future<void> updateBudget(Budget budget) async {
    try {
      _setLoading(true);
      await _db.updateBudget(budget);
      await _loadBudgets();
      _error = null;
    } catch (e) {
      _setError('Failed to update budget: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Delete budget
  Future<void> deleteBudget(int budgetId) async {
    try {
      _setLoading(true);
      await _db.deleteBudget(budgetId);
      await _loadBudgets();
      _error = null;
    } catch (e) {
      _setError('Failed to delete budget: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Get transactions for a specific category
  List<MpesaTransaction> getTransactionsByCategory(String category) {
    return _transactions.where((t) => t.category == category).toList();
  }

  // Get transactions for a specific date range
  List<MpesaTransaction> getTransactionsForDateRange(DateTime start, DateTime end) {
    return _transactions.where((t) => 
        t.date.isAfter(start.subtract(Duration(days: 1))) && 
        t.date.isBefore(end.add(Duration(days: 1)))
    ).toList();
  }

  // Get monthly summary
  Map<String, dynamic> getMonthlySummary({DateTime? month}) {
    final targetMonth = month ?? DateTime.now();
    final startOfMonth = DateTime(targetMonth.year, targetMonth.month, 1);
    final endOfMonth = DateTime(targetMonth.year, targetMonth.month + 1, 0, 23, 59, 59);
    
    final monthTransactions = getTransactionsForDateRange(startOfMonth, endOfMonth);
    
    double totalIncome = 0.0;
    double totalExpense = 0.0;
    Map<String, double> categorySpending = {};
    Map<String, int> categoryTransactionCount = {};
    
    for (var transaction in monthTransactions) {
      if (transaction.type == TransactionType.income) {
        totalIncome += transaction.amount;
      } else if (transaction.type == TransactionType.expense) {
        totalExpense += transaction.amount;
        
        // Update category spending
        categorySpending[transaction.category] = 
            (categorySpending[transaction.category] ?? 0.0) + transaction.amount;
        
        // Update category transaction count
        categoryTransactionCount[transaction.category] = 
            (categoryTransactionCount[transaction.category] ?? 0) + 1;
      }
    }
    
    // Calculate average daily spending based on actual days passed or remaining days
    final now = DateTime.now();
    int daysToConsider;
    
    if (now.year == targetMonth.year && now.month == targetMonth.month) {
      // Current month - use days passed
      daysToConsider = now.day;
    } else if (targetMonth.isBefore(DateTime(now.year, now.month, 1))) {
      // Past month - use total days in that month
      daysToConsider = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
    } else {
      // Future month - use 30 as default
      daysToConsider = 30;
    }
    
    final averageDailySpending = daysToConsider > 0 ? totalExpense / daysToConsider : 0.0;
    
    return {
      'month': targetMonth,
      'startOfMonth': startOfMonth,
      'endOfMonth': endOfMonth,
      'totalIncome': totalIncome,
      'totalExpense': totalExpense,
      'netAmount': totalIncome - totalExpense,
      'transactionCount': monthTransactions.length,
      'incomeTransactionCount': monthTransactions.where((t) => t.type == TransactionType.income).length,
      'expenseTransactionCount': monthTransactions.where((t) => t.type == TransactionType.expense).length,
      'categorySpending': categorySpending,
      'categoryTransactionCount': categoryTransactionCount,
      'averageDailySpending': averageDailySpending,
      'daysConsidered': daysToConsider,
      'projectedMonthlySpending': averageDailySpending * DateTime(targetMonth.year, targetMonth.month + 1, 0).day,
    };
  }

  // Get budget alerts
  Future<List<BudgetAlert>> getBudgetAlerts() async {
    try {
      return await _budgetService.checkBudgetAlerts();
    } catch (e) {
      print('Error getting budget alerts: $e');
      return [];
    }
  }

  // Start background SMS listener
  Future<void> startSmsListener() async {
    if (!_hasSmsPermission) return;
    
    try {
      await _backgroundSmsService.startListening();
      print('Background SMS listener started');
    } catch (e) {
      print('Error starting SMS listener: $e');
    }
  }

  // Stop background SMS listener
  void stopSmsListener() {
    _backgroundSmsService.stopListening();
    print('Background SMS listener stopped');
  }

  // Check if SMS listener is active
  bool get isSmsListenerActive => _backgroundSmsService.isListening;

  // Utility methods
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  // Recalculate all spent amounts to ensure consistency
  Future<void> recalculateSpentAmounts() async {
    try {
      await _db.recalculateAllSpentAmounts();
      // Reload data to reflect the updated amounts
      await loadData();
    } catch (e) {
      print('Error recalculating spent amounts: $e');
    }
  }
  
  // Validate data integrity
  Future<Map<String, dynamic>> validateDataIntegrity() async {
    try {
      return await _db.validateDataIntegrity();
    } catch (e) {
      print('Error validating data integrity: $e');
      return {
        'issues': ['Error during validation: $e'],
        'warnings': <String>[],
        'isValid': false,
        'hasWarnings': false,
      };
    }
  }

  // Refresh all data
  Future<void> refresh() async {
    _setLoading(true);
    try {
      await loadData();
      if (_hasSmsPermission) {
        // Full scan on manual refresh to verify all SMS are processed
        await _syncSmsMessages(full: true);
      }
      
      // Recalculate spent amounts to ensure data consistency
      await recalculateSpentAmounts();
      
      _error = null;
    } catch (e) {
      _setError('Failed to refresh data: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Theme methods
  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }

  void toggleTheme() {
    switch (_themeMode) {
      case ThemeMode.system:
        _themeMode = ThemeMode.light;
        break;
      case ThemeMode.light:
        _themeMode = ThemeMode.dark;
        break;
      case ThemeMode.dark:
        _themeMode = ThemeMode.system;
        break;
    }
    notifyListeners();
  }
}