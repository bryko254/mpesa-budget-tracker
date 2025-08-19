import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/transaction.dart';
import '../models/budget.dart';
import '../models/category.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  DatabaseHelper._internal();

  factory DatabaseHelper() {
    return _instance;
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'mpesa_budget.db');
    
    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await _createTransactionsTable(db);
    await _createBudgetsTable(db);
    await _createCategoriesTable(db);
    await _insertDefaultCategories(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Handle database upgrades here if needed
  }

  Future<void> _createTransactionsTable(Database db) async {
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount REAL NOT NULL,
        type TEXT NOT NULL,
        mpesa_type TEXT NOT NULL,
        description TEXT NOT NULL,
        date INTEGER NOT NULL,
        reference TEXT,
        balance REAL DEFAULT 0,
        category TEXT DEFAULT 'Others',
        created_at INTEGER DEFAULT (strftime('%s', 'now') * 1000)
      )
    ''');

    // Create indexes for better query performance
    await db.execute('CREATE INDEX idx_transactions_date ON transactions(date)');
    await db.execute('CREATE INDEX idx_transactions_category ON transactions(category)');
    await db.execute('CREATE INDEX idx_transactions_type ON transactions(type)');
  }

  Future<void> _createBudgetsTable(Database db) async {
    await db.execute('''
      CREATE TABLE budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        amount REAL NOT NULL,
        period TEXT NOT NULL,
        start_date INTEGER NOT NULL,
        end_date INTEGER NOT NULL,
        categories TEXT,
        is_active INTEGER DEFAULT 1,
        spent_amount REAL DEFAULT 0,
        created_at INTEGER DEFAULT (strftime('%s', 'now') * 1000)
      )
    ''');

    // Create indexes
    await db.execute('CREATE INDEX idx_budgets_period ON budgets(start_date, end_date)');
    await db.execute('CREATE INDEX idx_budgets_active ON budgets(is_active)');
  }

  Future<void> _createCategoriesTable(Database db) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE NOT NULL,
        icon TEXT DEFAULT '📝',
        allocated_amount REAL DEFAULT 0,
        spent_amount REAL DEFAULT 0,
        color TEXT DEFAULT '#2196F3',
        is_active INTEGER DEFAULT 1,
        created_at INTEGER DEFAULT (strftime('%s', 'now') * 1000)
      )
    ''');

    await db.execute('CREATE INDEX idx_categories_name ON categories(name)');
    await db.execute('CREATE INDEX idx_categories_active ON categories(is_active)');
  }

  Future<void> _insertDefaultCategories(Database db) async {
    final defaultCategories = Category.getDefaultCategories();
    
    for (Category category in defaultCategories) {
      await db.insert(
        'categories',
        category.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  // ==================== TRANSACTION OPERATIONS ====================
  
  Future<int> insertTransaction(MpesaTransaction transaction) async {
    // Validate transaction data
    if (!_validateTransaction(transaction)) {
      throw ArgumentError('Invalid transaction data');
    }
    
    final db = await database;
    
    // Insert transaction
    int transactionId = await db.insert(
      'transactions',
      transaction.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    
    // Only update category spent amount for expense transactions
    if (transaction.type == TransactionType.expense) {
      await _updateCategorySpentAmount(transaction.category);
      
      // Update budget spent amounts that include this category
      await _updateBudgetSpentAmounts();
    }
    
    return transactionId;
  }

  /// Check whether a transaction already exists to avoid duplicates
  Future<bool> transactionExists({String? reference, DateTime? date, double? amount, String? description}) async {
    final db = await database;
    
    // First try by reference if available and valid
    if (reference != null && reference.isNotEmpty && !reference.startsWith('REF')) {
      final List<Map<String, dynamic>> result = await db.rawQuery(
        'SELECT 1 FROM transactions WHERE reference = ? LIMIT 1',
        [reference],
      );
      if (result.isNotEmpty) return true;
    }

    // Check for exact amount, date and description match (within 1 minute)
    if (date != null && amount != null && amount > 0.0) {
      final startTime = date.subtract(Duration(minutes: 1)).millisecondsSinceEpoch;
      final endTime = date.add(Duration(minutes: 1)).millisecondsSinceEpoch;
      
      String query = 'SELECT 1 FROM transactions WHERE amount = ? AND date BETWEEN ? AND ?';
      List<dynamic> params = [amount, startTime, endTime];
      
      // If description is provided, include it in the check
      if (description != null && description.isNotEmpty) {
        query += ' AND description = ?';
        params.add(description);
      }
      
      query += ' LIMIT 1';
      
      final List<Map<String, dynamic>> result = await db.rawQuery(query, params);
      if (result.isNotEmpty) return true;
    }

    return false;
  }

  Future<List<MpesaTransaction>> getTransactions({
    int? limit,
    int? offset,
    String? category,
    TransactionType? type,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await database;
    
    String whereClause = '';
    List<dynamic> whereArgs = [];
    
    List<String> conditions = [];
    
    if (category != null) {
      conditions.add('category = ?');
      whereArgs.add(category);
    }
    
    if (type != null) {
      conditions.add('type = ?');
      whereArgs.add(type.name);
    }
    
    if (startDate != null) {
      conditions.add('date >= ?');
      whereArgs.add(startDate.millisecondsSinceEpoch);
    }
    
    if (endDate != null) {
      conditions.add('date <= ?');
      whereArgs.add(endDate.millisecondsSinceEpoch);
    }
    
    if (conditions.isNotEmpty) {
      whereClause = 'WHERE ${conditions.join(' AND ')}';
    }
    
    List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT * FROM transactions 
      $whereClause 
      ORDER BY date DESC
      ${limit != null ? 'LIMIT $limit' : ''}
      ${offset != null ? 'OFFSET $offset' : ''}
    ''', whereArgs);
    
    return List.generate(maps.length, (i) {
      return MpesaTransaction.fromMap(maps[i]);
    });
  }

  Future<MpesaTransaction?> getTransactionById(int id) async {
    final db = await database;
    
    List<Map<String, dynamic>> maps = await db.query(
      'transactions',
      where: 'id = ?',
      whereArgs: [id],
    );
    
    if (maps.isNotEmpty) {
      return MpesaTransaction.fromMap(maps.first);
    }
    return null;
  }

  Future<int> updateTransaction(MpesaTransaction transaction) async {
    final db = await database;
    
    // Get the old transaction to handle category changes
    final oldTransaction = await getTransactionById(transaction.id!);
    
    int result = await db.update(
      'transactions',
      transaction.toMap(),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
    
    if (result > 0) {
      // If category changed, update both old and new categories
      if (oldTransaction != null && oldTransaction.category != transaction.category) {
        if (oldTransaction.type == TransactionType.expense) {
          await _updateCategorySpentAmount(oldTransaction.category);
        }
        if (transaction.type == TransactionType.expense) {
          await _updateCategorySpentAmount(transaction.category);
        }
      } else {
        // Same category, just update if it's an expense
        if (transaction.type == TransactionType.expense) {
          await _updateCategorySpentAmount(transaction.category);
        }
      }
      
      // Update budget spent amounts
      await _updateBudgetSpentAmounts();
    }
    
    return result;
  }

  Future<int> deleteTransaction(int id) async {
    final db = await database;
    
    // Get transaction before deleting to update category
    final transaction = await getTransactionById(id);
    
    int result = await db.delete(
      'transactions',
      where: 'id = ?',
      whereArgs: [id],
    );
    
    if (transaction != null && result > 0) {
      // Only update category spent amount for expense transactions
      if (transaction.type == TransactionType.expense) {
        await _updateCategorySpentAmount(transaction.category);
        await _updateBudgetSpentAmounts();
      }
    }
    
    return result;
  }

  Future<List<Map<String, dynamic>>> getTransactionSummaryByCategory({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await database;
    
    String whereClause = '';
    List<dynamic> whereArgs = [];
    
    List<String> conditions = [];
    
    if (startDate != null) {
      conditions.add('date >= ?');
      whereArgs.add(startDate.millisecondsSinceEpoch);
    }
    
    if (endDate != null) {
      conditions.add('date <= ?');
      whereArgs.add(endDate.millisecondsSinceEpoch);
    }
    
    if (conditions.isNotEmpty) {
      whereClause = 'WHERE ${conditions.join(' AND ')}';
    }
    
    return await db.rawQuery('''
      SELECT 
        category,
        SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END) as total_expense,
        SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END) as total_income,
        COUNT(*) as transaction_count
      FROM transactions 
      $whereClause
      GROUP BY category
      ORDER BY total_expense DESC
    ''', whereArgs);
  }

  // ==================== BUDGET OPERATIONS ====================
  
  Future<int> insertBudget(Budget budget) async {
    // Validate budget data
    if (!_validateBudget(budget)) {
      throw ArgumentError('Invalid budget data');
    }
    
    final db = await database;
    return await db.insert(
      'budgets',
      budget.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Budget>> getBudgets({bool? isActive}) async {
    final db = await database;
    
    String whereClause = '';
    List<dynamic> whereArgs = [];
    
    if (isActive != null) {
      whereClause = 'WHERE is_active = ?';
      whereArgs.add(isActive ? 1 : 0);
    }
    
    List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT * FROM budgets 
      $whereClause 
      ORDER BY start_date DESC
    ''', whereArgs);
    
    List<Budget> budgets = List.generate(maps.length, (i) {
      return Budget.fromMap(maps[i]);
    });
    
    // Calculate actual spent amounts for each budget in parallel for better performance
    final List<Future<double>> spentAmountFutures = budgets.map((budget) => 
        _calculateBudgetSpentAmount(budget)).toList();
    final List<double> spentAmounts = await Future.wait(spentAmountFutures);
    
    for (int i = 0; i < budgets.length; i++) {
      budgets[i] = budgets[i].copyWith(spentAmount: spentAmounts[i]);
    }
    
    return budgets;
  }

  Future<Budget?> getBudgetById(int id) async {
    final db = await database;
    
    List<Map<String, dynamic>> maps = await db.query(
      'budgets',
      where: 'id = ?',
      whereArgs: [id],
    );
    
    if (maps.isNotEmpty) {
      Budget budget = Budget.fromMap(maps.first);
      double spentAmount = await _calculateBudgetSpentAmount(budget);
      return budget.copyWith(spentAmount: spentAmount);
    }
    return null;
  }

  Future<List<Budget>> getActiveBudgetsForDate(DateTime date) async {
    final db = await database;
    final timestamp = date.millisecondsSinceEpoch;
    
    List<Map<String, dynamic>> maps = await db.query(
      'budgets',
      where: 'is_active = ? AND start_date <= ? AND end_date >= ?',
      whereArgs: [1, timestamp, timestamp],
    );
    
    List<Budget> budgets = List.generate(maps.length, (i) {
      return Budget.fromMap(maps[i]);
    });
    
    // Calculate actual spent amounts in parallel
    final List<Future<double>> spentAmountFutures = budgets.map((budget) => 
        _calculateBudgetSpentAmount(budget)).toList();
    final List<double> spentAmounts = await Future.wait(spentAmountFutures);
    
    for (int i = 0; i < budgets.length; i++) {
      budgets[i] = budgets[i].copyWith(spentAmount: spentAmounts[i]);
    }
    
    return budgets;
  }

  Future<int> updateBudget(Budget budget) async {
    final db = await database;
    
    return await db.update(
      'budgets',
      budget.toMap(),
      where: 'id = ?',
      whereArgs: [budget.id],
    );
  }

  Future<int> deleteBudget(int id) async {
    final db = await database;
    
    return await db.delete(
      'budgets',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<double> _calculateBudgetSpentAmount(Budget budget) async {
    final db = await database;
    
    String whereClause = 'WHERE type = ? AND date >= ? AND date <= ?';
    List<dynamic> whereArgs = [
      'expense',
      budget.startDate.millisecondsSinceEpoch,
      budget.endDate.millisecondsSinceEpoch,
    ];
    
    // If budget has specific categories, filter by them
    if (budget.categories.isNotEmpty) {
      whereClause += ' AND category IN (${budget.categories.map((e) => '?').join(',')})';
      whereArgs.addAll(budget.categories);
    }
    
    List<Map<String, dynamic>> result = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0.0) as total 
      FROM transactions 
      $whereClause
    ''', whereArgs);
    
    double total = (result.first['total'] as num?)?.toDouble() ?? 0.0;
    return total;
  }

  Future<void> _updateBudgetSpentAmounts() async {
    try {
      final db = await database;
      final budgets = await getBudgets(isActive: true);
      
      for (Budget budget in budgets) {
        if (budget.id != null) {
          double spentAmount = await _calculateBudgetSpentAmount(budget);
          
          // Direct database update to avoid recursive calls
          await db.update(
            'budgets',
            {'spent_amount': spentAmount},
            where: 'id = ?',
            whereArgs: [budget.id],
          );
        }
      }
    } catch (e) {
      print('Error updating budget spent amounts: $e');
    }
  }

  // ==================== CATEGORY OPERATIONS ====================
  
  Future<int> insertCategory(Category category) async {
    final db = await database;
    return await db.insert(
      'categories',
      category.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Category>> getCategories({bool? isActive}) async {
    final db = await database;
    
    String whereClause = '';
    List<dynamic> whereArgs = [];
    
    if (isActive != null) {
      whereClause = 'WHERE is_active = ?';
      whereArgs.add(isActive ? 1 : 0);
    }
    
    List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT * FROM categories 
      $whereClause 
      ORDER BY name ASC
    ''', whereArgs);
    
    List<Category> categories = List.generate(maps.length, (i) {
      return Category.fromMap(maps[i]);
    });
    
    // Calculate actual spent amounts for each category in parallel
    final List<Future<double>> spentAmountFutures = categories.map((category) => 
        _calculateCategorySpentAmount(category.name)).toList();
    final List<double> spentAmounts = await Future.wait(spentAmountFutures);
    
    for (int i = 0; i < categories.length; i++) {
      categories[i] = categories[i].copyWith(spentAmount: spentAmounts[i]);
    }
    
    return categories;
  }

  Future<Category?> getCategoryByName(String name) async {
    final db = await database;
    
    List<Map<String, dynamic>> maps = await db.query(
      'categories',
      where: 'name = ?',
      whereArgs: [name],
    );
    
    if (maps.isNotEmpty) {
      Category category = Category.fromMap(maps.first);
      double spentAmount = await _calculateCategorySpentAmount(name);
      return category.copyWith(spentAmount: spentAmount);
    }
    return null;
  }

  Future<int> updateCategory(Category category) async {
    final db = await database;
    
    return await db.update(
      'categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  Future<int> deleteCategory(int id) async {
    final db = await database;
    
    return await db.delete(
      'categories',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<double> _calculateCategorySpentAmount(String categoryName) async {
    final db = await database;
    
    List<Map<String, dynamic>> result = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0.0) as total 
      FROM transactions 
      WHERE type = ? AND category = ?
    ''', ['expense', categoryName]);
    
    double total = (result.first['total'] as num?)?.toDouble() ?? 0.0;
    return total;
  }

  Future<void> _updateCategorySpentAmount(String categoryName) async {
    try {
      double spentAmount = await _calculateCategorySpentAmount(categoryName);
      final db = await database;
      
      await db.update(
        'categories',
        {'spent_amount': spentAmount},
        where: 'name = ?',
        whereArgs: [categoryName],
      );
    } catch (e) {
      print('Error updating category spent amount for $categoryName: $e');
    }
  }

  // ==================== UTILITY METHODS ====================
  
  /// Validate transaction data before insertion
  bool _validateTransaction(MpesaTransaction transaction) {
    // Check for required fields
    if (transaction.amount <= 0) {
      print('Invalid transaction amount: ${transaction.amount}');
      return false;
    }
    
    if (transaction.description.trim().isEmpty) {
      print('Invalid transaction description: empty');
      return false;
    }
    
    if (transaction.category.trim().isEmpty) {
      print('Invalid transaction category: empty');
      return false;
    }
    
    // Validate date is not too far in the future
    final now = DateTime.now();
    final maxFutureDate = now.add(Duration(days: 1));
    if (transaction.date.isAfter(maxFutureDate)) {
      print('Invalid transaction date: too far in future ${transaction.date}');
      return false;
    }
    
    // Validate balance is non-negative when provided
    if (transaction.balance < 0) {
      print('Invalid transaction balance: ${transaction.balance}');
      return false;
    }
    
    return true;
  }
  
  /// Validate budget data before insertion
  bool _validateBudget(Budget budget) {
    // Check for required fields
    if (budget.amount <= 0) {
      print('Invalid budget amount: ${budget.amount}');
      return false;
    }
    
    if (budget.name.trim().isEmpty) {
      print('Invalid budget name: empty');
      return false;
    }
    
    // Validate date range
    if (budget.endDate.isBefore(budget.startDate)) {
      print('Invalid budget date range: end before start');
      return false;
    }
    
    // Validate spent amount is non-negative
    if (budget.spentAmount < 0) {
      print('Invalid budget spent amount: ${budget.spentAmount}');
      return false;
    }
    
    return true;
  }

  /// Recalculate all spent amounts for budgets and categories to ensure consistency
  Future<void> recalculateAllSpentAmounts() async {
    try {
      print('Recalculating all spent amounts...');
      
      // Update all category spent amounts
      final categories = await getCategories();
      for (Category category in categories) {
        await _updateCategorySpentAmount(category.name);
      }
      
      // Update all budget spent amounts
      await _updateBudgetSpentAmounts();
      
      print('Spent amounts recalculated successfully');
    } catch (e) {
      print('Error recalculating spent amounts: $e');
    }
  }
  
  /// Validate data integrity
  Future<Map<String, dynamic>> validateDataIntegrity() async {
    try {
      final issues = <String>[];
      final warnings = <String>[];
      
      // Check for negative amounts
      final db = await database;
      final negativeAmounts = await db.rawQuery('''
        SELECT COUNT(*) as count FROM transactions WHERE amount < 0
      ''');
      
      if ((negativeAmounts.first['count'] as int) > 0) {
        issues.add('Found transactions with negative amounts');
      }
      
      // Check for missing categories
      final missingCategories = await db.rawQuery('''
        SELECT DISTINCT category FROM transactions 
        WHERE category NOT IN (SELECT name FROM categories)
      ''');
      
      if (missingCategories.isNotEmpty) {
        warnings.add('Found transactions with undefined categories: ${missingCategories.map((e) => e['category']).join(', ')}');
      }
      
      // Check for future transactions (more than 1 day ahead)
      final now = DateTime.now();
      final maxFutureDate = now.add(Duration(days: 1));
      final futureTransactions = await db.rawQuery('''
        SELECT COUNT(*) as count FROM transactions WHERE date > ?
      ''', [maxFutureDate.millisecondsSinceEpoch]);
      
      if ((futureTransactions.first['count'] as int) > 0) {
        warnings.add('Found transactions dated too far in the future');
      }
      
      // Check for invalid budget date ranges
      final invalidBudgets = await db.rawQuery('''
        SELECT COUNT(*) as count FROM budgets WHERE end_date < start_date
      ''');
      
      if ((invalidBudgets.first['count'] as int) > 0) {
        issues.add('Found budgets with invalid date ranges');
      }
      
      return {
        'issues': issues,
        'warnings': warnings,
        'isValid': issues.isEmpty,
        'hasWarnings': warnings.isNotEmpty,
      };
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
  
  Future<void> clearAllData() async {
    final db = await database;
    
    await db.delete('transactions');
    await db.delete('budgets');
    await db.delete('categories');
    
    // Re-insert default categories
    await _insertDefaultCategories(db);
  }

  Future<Map<String, dynamic>> getDatabaseStats() async {
    final db = await database;
    
    List<Map<String, dynamic>> transactionCount = await db.rawQuery(
      'SELECT COUNT(*) as count FROM transactions'
    );
    
    List<Map<String, dynamic>> budgetCount = await db.rawQuery(
      'SELECT COUNT(*) as count FROM budgets'
    );
    
    List<Map<String, dynamic>> categoryCount = await db.rawQuery(
      'SELECT COUNT(*) as count FROM categories'
    );
    
    return {
      'transactions': transactionCount.first['count'] ?? 0,
      'budgets': budgetCount.first['count'] ?? 0,
      'categories': categoryCount.first['count'] ?? 0,
    };
  }

  Future<void> closeDatabase() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}