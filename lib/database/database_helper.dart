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
    final db = await database;
    
    // Insert transaction
    int transactionId = await db.insert(
      'transactions',
      transaction.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    
    // Update category spent amount
    await _updateCategorySpentAmount(transaction.category);
    
    // Update budget spent amounts
    await _updateBudgetSpentAmounts();
    
    return transactionId;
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
    
    return await db.update(
      'transactions',
      transaction.toMap(),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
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
      await _updateCategorySpentAmount(transaction.category);
      await _updateBudgetSpentAmounts();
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
    
    // Calculate actual spent amounts for each budget
    for (int i = 0; i < budgets.length; i++) {
      double spentAmount = await _calculateBudgetSpentAmount(budgets[i]);
      budgets[i] = budgets[i].copyWith(spentAmount: spentAmount);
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
    
    // Calculate actual spent amounts
    for (int i = 0; i < budgets.length; i++) {
      double spentAmount = await _calculateBudgetSpentAmount(budgets[i]);
      budgets[i] = budgets[i].copyWith(spentAmount: spentAmount);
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
      SELECT SUM(amount) as total 
      FROM transactions 
      $whereClause
    ''', whereArgs);
    
    return result.first['total'] ?? 0.0;
  }

  Future<void> _updateBudgetSpentAmounts() async {
    final budgets = await getBudgets(isActive: true);
    
    for (Budget budget in budgets) {
      if (budget.id != null) {
        double spentAmount = await _calculateBudgetSpentAmount(budget);
        await updateBudget(budget.copyWith(spentAmount: spentAmount));
      }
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
    
    // Calculate actual spent amounts for each category
    for (int i = 0; i < categories.length; i++) {
      double spentAmount = await _calculateCategorySpentAmount(categories[i].name);
      categories[i] = categories[i].copyWith(spentAmount: spentAmount);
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
      SELECT SUM(amount) as total 
      FROM transactions 
      WHERE type = ? AND category = ?
    ''', ['expense', categoryName]);
    
    return result.first['total'] ?? 0.0;
  }

  Future<void> _updateCategorySpentAmount(String categoryName) async {
    double spentAmount = await _calculateCategorySpentAmount(categoryName);
    
    await database.then((db) async {
      await db.update(
        'categories',
        {'spent_amount': spentAmount},
        where: 'name = ?',
        whereArgs: [categoryName],
      );
    });
  }

  // ==================== UTILITY METHODS ====================
  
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