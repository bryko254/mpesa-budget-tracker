import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';
import '../providers/app_provider.dart';
import '../models/transaction.dart';
import '../models/budget.dart';
import 'transactions_screen.dart';
import 'budget_screen.dart';
import 'analytics_screen.dart';
import '../widgets/shimmer_loading.dart';

class DashboardScreen extends StatefulWidget {
  @override
  _DashboardScreenState createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> 
    with TickerProviderStateMixin {
  final currencyFormat = NumberFormat('#,##0.00');
  final RefreshController _refreshController = RefreshController(initialRefresh: false);
  late AnimationController _cardsAnimationController;
  late Animation<Offset> _slideAnimation;
  
  @override
  void initState() {
    super.initState();
    
    // Initialize animations
    _cardsAnimationController = AnimationController(
      duration: Duration(milliseconds: 800),
      vsync: this,
    );
    
    _slideAnimation = Tween<Offset>(
      begin: Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _cardsAnimationController,
      curve: Curves.easeOutQuart,
    ));
    
    _loadDashboardData();
  }
  
  @override
  void dispose() {
    _refreshController.dispose();
    _cardsAnimationController.dispose();
    super.dispose();
  }

  Future<void> _loadDashboardData() async {
    final provider = Provider.of<AppProvider>(context, listen: false);
    await provider.loadData();
    
    // Start animations
    await Future.delayed(Duration(milliseconds: 200));
    _cardsAnimationController.forward();
  }

  Future<void> _onRefresh() async {
    HapticFeedback.lightImpact();
    final provider = Provider.of<AppProvider>(context, listen: false);
    await provider.refresh();
    _refreshController.refreshCompleted();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF5F5F5),
      body: Consumer<AppProvider>(
        builder: (context, provider, child) {
          return SafeArea(
            child: SmartRefresher(
              controller: _refreshController,
              onRefresh: _onRefresh,
              header: CustomHeader(
                builder: (context, mode) {
                  Widget body;
                  if (mode == RefreshStatus.idle) {
                    body = Text("Pull down to refresh");
                  } else if (mode == RefreshStatus.refreshing) {
                    body = CircularProgressIndicator(
                      strokeWidth: 2.0,
                      color: Color(0xFF4CAF50),
                    );
                  } else if (mode == RefreshStatus.completed) {
                    body = Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check, color: Color(0xFF4CAF50)),
                        SizedBox(width: 4),
                        Text("Refresh completed"),
                      ],
                    );
                  } else {
                    body = Text("Release to refresh");
                  }
                  return Container(
                    height: 60.0,
                    child: Center(child: body),
                  );
                },
              ),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _buildCustomHeader(context, provider),
                    if (provider.isLoading)
                      _buildLoadingState()
                    else ...[
                      SizedBox(height: 24),
                      _buildDailyBudgetCard(provider),
                      SizedBox(height: 24),
                      SlideTransition(
                        position: _slideAnimation,
                        child: _buildActiveBudgets(provider),
                      ),
                      SizedBox(height: 24),
                      SlideTransition(
                        position: _slideAnimation,
                        child: _buildRecentTransactions(provider),
                      ),
                      SizedBox(height: 24),
                      SlideTransition(
                        position: _slideAnimation,
                        child: _buildQuickActions(context),
                      ),
                      SizedBox(height: 80), // Extra space for FAB
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddExpenseDialog(context),
        label: Text("Add Expense", style: TextStyle(fontWeight: FontWeight.w600)),
        icon: Icon(Icons.add),
        backgroundColor: Color(0xFF4CAF50),
        foregroundColor: Colors.white,
      ),
    );
  }

  Widget _buildLoadingState() {
    return Column(
      children: [
        DashboardStatsShimmer(),
        BudgetCardShimmer(),
        DashboardStatsShimmer(),
        TransactionShimmer(),
        TransactionShimmer(),
      ],
    );
  }

  Widget _buildCustomHeader(BuildContext context, AppProvider provider) {
    final monthlySummary = provider.getMonthlySummary();
    
    // Calculate actual balance from the latest transaction with balance info
    final latestTransactionWithBalance = provider.transactions
        .where((t) => t.balance > 0)
        .isNotEmpty
        ? provider.transactions
            .where((t) => t.balance > 0)
            .reduce((a, b) => a.date.isAfter(b.date) ? a : b)
        : null;
    
    // Use latest balance if available, otherwise use net amount calculation
    final totalBalance = latestTransactionWithBalance?.balance ?? 
                        (monthlySummary['netAmount'] as double);
    
    return Container(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF4CAF50), Color(0xFF2E7D32)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row with greeting and actions
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'M-Pesa Tracker',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              Row(
                children: [
                  if (!provider.hasSmsPermission)
                    Container(
                      margin: EdgeInsets.only(right: 8),
                      child: IconButton(
                        icon: Container(
                          padding: EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Color(0xFFF44336),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.sms, color: Colors.white, size: 18),
                        ),
                        onPressed: () => _requestSmsPermissions(context, provider),
                        tooltip: 'Grant SMS Permission',
                      ),
                    ),
                  PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert, color: Colors.white),
                    onSelected: (value) {
                      switch (value) {
                        case 'theme':
                          provider.toggleTheme();
                          break;
                        case 'refresh':
                          provider.refresh();
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'theme',
                        child: Row(
                          children: [
                            Icon(Icons.brightness_6),
                            SizedBox(width: 8),
                            Text('Toggle Theme'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'refresh',
                        child: Row(
                          children: [
                            Icon(Icons.refresh),
                            SizedBox(width: 8),
                            Text('Refresh'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: 16),
          // Greeting and date
          Text(
            'Good ${_getGreeting()}, User!',
            style: TextStyle(
              fontSize: 16,
              color: Colors.white.withOpacity(0.9),
            ),
          ),
          Text(
            DateFormat('EEEE, MMMM d, yyyy').format(DateTime.now()),
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withOpacity(0.7),
            ),
          ),
          SizedBox(height: 20),
          // Total balance card
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total Balance',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'KSH ${NumberFormat('#,##0.00').format(totalBalance)}',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 12),
                // Quick stats row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildQuickStatItem(
                      'Income',
                      monthlySummary['totalIncome'] as double,
                      Icons.trending_up,
                    ),
                    Container(
                      width: 1,
                      height: 30,
                      color: Colors.white.withOpacity(0.3),
                    ),
                    _buildQuickStatItem(
                      'Expenses',
                      monthlySummary['totalExpense'] as double,
                      Icons.trending_down,
                    ),
                    Container(
                      width: 1,
                      height: 30,
                      color: Colors.white.withOpacity(0.3),
                    ),
                    _buildQuickStatItem(
                      'Transactions',
                      (monthlySummary['transactionCount'] as int).toDouble(),
                      Icons.receipt,
                      isCount: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStatItem(String label, double value, IconData icon, {bool isCount = false}) {
    return Column(
      children: [
        Icon(icon, color: Colors.white.withOpacity(0.8), size: 20),
        SizedBox(height: 4),
        Text(
          isCount ? value.toInt().toString() : 'KSH ${NumberFormat('#,##0').format(value)}',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.7),
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Morning';
    if (hour < 17) return 'Afternoon';
    return 'Evening';
  }

  Widget _buildDailyBudgetCard(AppProvider provider) {
    final monthlySummary = provider.getMonthlySummary();
    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);
    final todayEnd = DateTime(today.year, today.month, today.day, 23, 59, 59);
    
    // Get today's expense transactions using the same filtering logic as transaction screen
    final todayTransactions = provider.transactions.where((t) => 
        t.date.isAfter(todayStart.subtract(Duration(milliseconds: 1))) &&
        t.date.isBefore(todayEnd.add(Duration(milliseconds: 1))) &&
        t.type == TransactionType.expense
    ).toList();
    
    final todaySpent = todayTransactions.fold(0.0, (sum, t) => sum + t.amount);
    
    // Use a more realistic daily budget calculation
    final totalIncome = monthlySummary['totalIncome'] as double;
    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
    final dailyBudget = totalIncome > 0 ? (totalIncome / daysInMonth) : 0.0;
    final spentPercentage = dailyBudget > 0 ? (todaySpent / dailyBudget).clamp(0.0, 1.0) : 0.0;
    
    Color progressColor;
    if (spentPercentage >= 1.0) {
      progressColor = Color(0xFFF44336);
    } else if (spentPercentage >= 0.8) {
      progressColor = Color(0xFFFF9800);
    } else {
      progressColor = Color(0xFF4CAF50);
    }

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Today's Budget",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF212121)),
                  ),
                  Icon(Icons.calendar_today, color: Color(0xFF757575)),
                ],
              ),
              SizedBox(height: 24),
              // Circular progress indicator
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    child: CircularProgressIndicator(
                      value: spentPercentage,
                      strokeWidth: 8,
                      backgroundColor: Color(0xFFE0E0E0),
                      valueColor: AlwaysStoppedAnimation(progressColor),
                    ),
                  ),
                  Column(
                    children: [
                      Text(
                        "KSH ${NumberFormat('#,##0').format(todaySpent)}",
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF212121)),
                      ),
                      Text(
                        "of KSH ${NumberFormat('#,##0').format(dailyBudget)}",
                        style: TextStyle(color: Color(0xFF757575), fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
              SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Spent Today',
                        style: TextStyle(color: Color(0xFF757575), fontSize: 12),
                      ),
                      Text(
                        'KSH ${NumberFormat('#,##0').format(todaySpent)}',
                        style: TextStyle(fontWeight: FontWeight.w600, color: progressColor, fontSize: 14),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Remaining',
                        style: TextStyle(color: Color(0xFF757575), fontSize: 12),
                      ),
                      Text(
                        'KSH ${NumberFormat('#,##0').format((dailyBudget - todaySpent).clamp(0.0, double.infinity))}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: (dailyBudget - todaySpent) >= 0 ? Color(0xFF4CAF50) : Color(0xFFF44336),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }


  Widget _buildActiveBudgets(AppProvider provider) {
    final activeBudgets = provider.activeBudgets;
    
    if (activeBudgets.isEmpty) {
      return Container(
        margin: EdgeInsets.symmetric(horizontal: 16),
        child: Card(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            padding: EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(Icons.account_balance_wallet, size: 48, color: Color(0xFF757575)),
                SizedBox(height: 16),
                Text(
                  'No Active Budgets',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF212121)),
                ),
                SizedBox(height: 8),
                Text(
                  'Create your first budget to start tracking expenses',
                  style: TextStyle(color: Color(0xFF757575)),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => BudgetScreen()),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFF4CAF50),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Text('Create Budget'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Color(0xFF4CAF50).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.account_balance_wallet_rounded,
                          color: Color(0xFF4CAF50),
                          size: 20,
                        ),
                      ),
                      SizedBox(width: 12),
                      Text(
                        'Active Budgets',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF212121),
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Color(0xFF4CAF50).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => BudgetScreen()),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'View All',
                            style: TextStyle(
                              color: Color(0xFF4CAF50),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward, color: Color(0xFF4CAF50), size: 14),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16),
              ...activeBudgets.take(2).map((budget) => Container(
                margin: EdgeInsets.only(bottom: 12),
                child: _buildEnhancedBudgetCard(budget),
              )).toList(),
            ],
          ),
        ),
      ),
    );
  }


  Widget _buildEnhancedBudgetCard(Budget budget) {
    final spentPercentage = budget.spentPercentage;
    final remainingAmount = budget.remainingAmount;
    
    Color progressColor;
    if (budget.isOverBudget) {
      progressColor = Color(0xFFF44336);
    } else if (budget.isNearLimit) {
      progressColor = Color(0xFFFF9800);
    } else {
      progressColor = Color(0xFF4CAF50);
    }

    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Color(0xFFE0E0E0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  budget.name,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF212121),
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: progressColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  budget.statusText,
                  style: TextStyle(
                    color: progressColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          LinearProgressIndicator(
            value: spentPercentage.clamp(0.0, 1.0),
            backgroundColor: Color(0xFFE0E0E0),
            valueColor: AlwaysStoppedAnimation<Color>(progressColor),
            minHeight: 6,
          ),
          SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Spent',
                    style: TextStyle(
                      color: Color(0xFF757575),
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'KSH ${NumberFormat('#,##0').format(budget.spentAmount)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: progressColor,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Remaining',
                    style: TextStyle(
                      color: Color(0xFF757575),
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'KSH ${NumberFormat('#,##0').format(remainingAmount.clamp(0.0, double.infinity))}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: remainingAmount >= 0 ? Color(0xFF4CAF50) : Color(0xFFF44336),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Budget: ${budget.formattedAmount}',
                style: TextStyle(
                  color: Color(0xFF757575),
                  fontSize: 11,
                ),
              ),
              Text(
                '${(spentPercentage * 100).toStringAsFixed(1)}%',
                style: TextStyle(
                  color: Color(0xFF757575),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }


  Widget _buildRecentTransactions(AppProvider provider) {
    final recentTransactions = provider.recentTransactions.take(5).toList();
    
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Recent Transactions",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF212121)),
              ),
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => TransactionsScreen()),
                ),
                child: Text("See All", style: TextStyle(color: Color(0xFF4CAF50), fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          SizedBox(height: 16),
          // Transaction list with proper spacing
          if (recentTransactions.isEmpty)
            Container(
              height: 120,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.receipt, size: 48, color: Color(0xFF757575)),
                    SizedBox(height: 8),
                    Text(
                      'No transactions yet',
                      style: TextStyle(color: Color(0xFF757575)),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListView.separated(
                shrinkWrap: true,
                physics: NeverScrollableScrollPhysics(),
                padding: EdgeInsets.all(16),
                itemBuilder: (context, index) => _buildEnhancedTransactionItem(recentTransactions[index]),
                separatorBuilder: (context, index) => Divider(height: 24, color: Color(0xFFE0E0E0)),
                itemCount: recentTransactions.length,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEnhancedTransactionItem(MpesaTransaction transaction) {
    final isExpense = transaction.type == TransactionType.expense;
    final categoryColor = isExpense ? Color(0xFFF44336) : Color(0xFF4CAF50);
    
    return Container(
      padding: EdgeInsets.zero,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: CircleAvatar(
          radius: 20,
          backgroundColor: categoryColor.withOpacity(0.1),
          child: Text(
            transaction.categoryIcon,
            style: TextStyle(fontSize: 18),
          ),
        ),
        title: Text(
          transaction.description,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 14,
            color: Color(0xFF212121),
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${transaction.category} • ${transaction.shortDate}',
          style: TextStyle(
            color: Color(0xFF757575),
            fontSize: 12,
          ),
        ),
        trailing: Text(
          '${isExpense ? '-' : '+'}KSH ${NumberFormat('#,##0').format(transaction.amount)}',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: categoryColor,
            fontSize: 14,
          ),
        ),
      ),
    );
  }


  Widget _buildQuickActions(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Quick Actions',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF212121),
                ),
              ),
              SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _buildActionButton(
                      'Sync SMS',
                      Icons.sync,
                      Color(0xFF2196F3),
                      () => _syncSms(context),
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: _buildActionButton(
                      'New Budget',
                      Icons.account_balance,
                      Color(0xFF4CAF50),
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => BudgetScreen()),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildActionButton(
                      'Analytics',
                      Icons.analytics,
                      Color(0xFF9C27B0),
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => AnalyticsScreen()),
                      ),
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: _buildActionButton(
                      'Transactions',
                      Icons.list,
                      Color(0xFFFF9800),
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => TransactionsScreen()),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton(String label, IconData icon, Color color, VoidCallback onTap) {
    return Material(
      color: color.withOpacity(0.1),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          child: Column(
            children: [
              Icon(icon, color: color, size: 28),
              SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _requestSmsPermissions(BuildContext context, AppProvider provider) async {
    final granted = await provider.requestSmsPermissions();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          granted 
              ? 'SMS permissions granted. Syncing messages...' 
              : 'SMS permissions denied. Manual entry required.',
        ),
        backgroundColor: granted ? Colors.green : Colors.red,
      ),
    );
  }

  Future<void> _syncSms(BuildContext context) async {
    final provider = Provider.of<AppProvider>(context, listen: false);
    
    if (!provider.hasSmsPermission) {
      await _requestSmsPermissions(context, provider);
      return;
    }
    
    await provider.refresh();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('SMS messages synced successfully'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _showAddExpenseDialog(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Add Expense feature coming soon!'),
        backgroundColor: Color(0xFF4CAF50),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}