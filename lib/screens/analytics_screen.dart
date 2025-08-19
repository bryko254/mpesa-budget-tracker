import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../providers/app_provider.dart';
import '../models/transaction.dart';

class AnalyticsScreen extends StatefulWidget {
  @override
  _AnalyticsScreenState createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final currencyFormat = NumberFormat('#,##0.00');

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Analytics'),
        backgroundColor: Colors.blue[600],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'Overview'),
            Tab(text: 'Categories'),
            Tab(text: 'Trends'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOverviewTab(),
          _buildCategoriesTab(),
          _buildTrendsTab(),
        ],
      ),
    );
  }

  Widget _buildOverviewTab() {
    return Consumer<AppProvider>(
      builder: (context, provider, child) {
        final monthlySummary = provider.getMonthlySummary();
        final currentBalance = monthlySummary['netAmount'] as double;
        
        return SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Current Month Summary
              Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Current Month Summary',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _buildSummaryCard(
                              'Total Income',
                              'KSh ${currencyFormat.format(monthlySummary['totalIncome'])}',
                              Colors.green,
                              Icons.trending_up,
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: _buildSummaryCard(
                              'Total Expenses',
                              'KSh ${currencyFormat.format(monthlySummary['totalExpense'])}',
                              Colors.red,
                              Icons.trending_down,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildSummaryCard(
                              'Net Amount',
                              'KSh ${currencyFormat.format(currentBalance)}',
                              currentBalance >= 0 ? Colors.blue : Colors.orange,
                              Icons.account_balance_wallet,
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: _buildSummaryCard(
                              'Transactions',
                              '${monthlySummary['transactionCount']}',
                              Colors.purple,
                              Icons.receipt,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              
              SizedBox(height: 16),
              
              // Spending by Category Pie Chart
              Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Spending by Category',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 16),
                      Container(
                        height: 250,
                        child: _buildSpendingPieChart(monthlySummary['categorySpending'] as Map<String, double>),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCategoriesTab() {
    return Consumer<AppProvider>(
      builder: (context, provider, child) {
        final monthlySummary = provider.getMonthlySummary();
        final categorySpending = monthlySummary['categorySpending'] as Map<String, double>;
        
        if (categorySpending.isEmpty) {
          return _buildEmptyState('No category data available');
        }

        final sortedCategories = categorySpending.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        return ListView.builder(
          padding: EdgeInsets.all(16),
          itemCount: sortedCategories.length + 1, // +1 for header
          itemBuilder: (context, index) {
            if (index == 0) {
              return Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Category Breakdown',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'This Month\'s Spending',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
            
            final entry = sortedCategories[index - 1];
            final totalSpending = categorySpending.values.fold(0.0, (sum, value) => sum + value);
            final percentage = (entry.value / totalSpending) * 100;
            
            return _buildCategoryCard(entry.key, entry.value, percentage);
          },
        );
      },
    );
  }

  Widget _buildTrendsTab() {
    return Consumer<AppProvider>(
      builder: (context, provider, child) {
        return SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              // Weekly Spending Trend
              Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Weekly Spending Trend',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 16),
                      Container(
                        height: 200,
                        child: _buildWeeklyTrendChart(provider.transactions),
                      ),
                    ],
                  ),
                ),
              ),
              
              SizedBox(height: 16),
              
              // Monthly Comparison
              Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Monthly Comparison',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 16),
                      Container(
                        height: 200,
                        child: _buildMonthlyComparisonChart(provider.transactions),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummaryCard(String title, String amount, Color color, IconData icon) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            amount,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpendingPieChart(Map<String, double> categorySpending) {
    if (categorySpending.isEmpty) {
      return Center(
        child: Text('No spending data available'),
      );
    }

    final sortedEntries = categorySpending.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    
    final colors = [
      Colors.blue[400]!,
      Colors.green[400]!,
      Colors.orange[400]!,
      Colors.purple[400]!,
      Colors.red[400]!,
      Colors.teal[400]!,
      Colors.pink[400]!,
      Colors.indigo[400]!,
    ];

    List<PieChartSectionData> sections = [];
    
    for (int i = 0; i < sortedEntries.length && i < 8; i++) {
      final entry = sortedEntries[i];
      final total = categorySpending.values.fold(0.0, (sum, value) => sum + value);
      final percentage = (entry.value / total) * 100;
      
      sections.add(
        PieChartSectionData(
          color: colors[i % colors.length],
          value: entry.value,
          title: percentage > 5 ? '${percentage.toStringAsFixed(1)}%' : '',
          radius: 100,
          titleStyle: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: PieChart(
            PieChartData(
              sections: sections,
              borderData: FlBorderData(show: false),
              sectionsSpace: 2,
              centerSpaceRadius: 0,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: sortedEntries.take(8).toList().asMap().entries.map((entry) {
              final index = entry.key;
              final categoryEntry = entry.value;
              return Container(
                margin: EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: colors[index % colors.length],
                        shape: BoxShape.circle,
                      ),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            categoryEntry.key,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'KSh ${currencyFormat.format(categoryEntry.value)}',
                            style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryCard(String category, double amount, double percentage) {
    final color = _getCategoryColor(category);
    
    return Card(
      margin: EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withOpacity(0.2),
          child: Text(
            _getCategoryIcon(category),
            style: TextStyle(fontSize: 20),
          ),
        ),
        title: Text(
          category,
          style: TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Text('${percentage.toStringAsFixed(1)}% of total spending'),
        trailing: Text(
          'KSh ${currencyFormat.format(amount)}',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: color,
          ),
        ),
      ),
    );
  }

  Widget _buildWeeklyTrendChart(List<MpesaTransaction> transactions) {
    final now = DateTime.now();
    final last7Days = List.generate(7, (index) => 
        now.subtract(Duration(days: 6 - index)));
    
    Map<int, double> dailySpending = {};
    
    for (var transaction in transactions) {
      if (transaction.type == TransactionType.expense) {
        final daysDiff = now.difference(transaction.date).inDays;
        if (daysDiff >= 0 && daysDiff < 7) {
          final dayIndex = 6 - daysDiff;
          dailySpending[dayIndex] = (dailySpending[dayIndex] ?? 0.0) + transaction.amount;
        }
      }
    }
    
    if (dailySpending.isEmpty) {
      return Center(child: Text('No spending data for the last 7 days'));
    }
    
    List<FlSpot> spots = [];
    for (int i = 0; i < 7; i++) {
      spots.add(FlSpot(i.toDouble(), dailySpending[i] ?? 0.0));
    }
    
    return LineChart(
      LineChartData(
        gridData: FlGridData(show: true),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                return Text(
                  '${(value / 1000).toStringAsFixed(0)}K',
                  style: TextStyle(fontSize: 10),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final date = last7Days[value.toInt()];
                return Text(
                  DateFormat('E').format(date),
                  style: TextStyle(fontSize: 10),
                );
              },
            ),
          ),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: true),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: Colors.blue,
            barWidth: 3,
            dotData: FlDotData(show: true),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyComparisonChart(List<MpesaTransaction> transactions) {
    final now = DateTime.now();
    final last6Months = List.generate(6, (index) {
      final month = DateTime(now.year, now.month - (5 - index), 1);
      return month;
    });
    
    Map<int, double> monthlySpending = {};
    
    for (var transaction in transactions) {
      if (transaction.type == TransactionType.expense) {
        for (int i = 0; i < last6Months.length; i++) {
          final month = last6Months[i];
          final nextMonth = DateTime(month.year, month.month + 1, 1);
          
          if (transaction.date.isAfter(month.subtract(Duration(days: 1))) &&
              transaction.date.isBefore(nextMonth)) {
            monthlySpending[i] = (monthlySpending[i] ?? 0.0) + transaction.amount;
            break;
          }
        }
      }
    }
    
    if (monthlySpending.isEmpty) {
      return Center(child: Text('No spending data for the last 6 months'));
    }
    
    List<BarChartGroupData> barGroups = [];
    for (int i = 0; i < 6; i++) {
      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: monthlySpending[i] ?? 0.0,
              color: Colors.blue,
              width: 20,
            ),
          ],
        ),
      );
    }
    
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: monthlySpending.values.isNotEmpty 
            ? monthlySpending.values.reduce((a, b) => a > b ? a : b) * 1.2 
            : 1000,
        barGroups: barGroups,
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                return Text(
                  '${(value / 1000).toStringAsFixed(0)}K',
                  style: TextStyle(fontSize: 10),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                if (value.toInt() < last6Months.length) {
                  final month = last6Months[value.toInt()];
                  return Text(
                    DateFormat('MMM').format(month),
                    style: TextStyle(fontSize: 10),
                  );
                }
                return Text('');
              },
            ),
          ),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: true),
        gridData: FlGridData(show: true),
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.analytics, size: 64, color: Colors.grey),
          SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 8),
          Text(
            'Complete some transactions to see analytics',
            style: TextStyle(color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Color _getCategoryColor(String category) {
    final colors = {
      'Groceries': Colors.green,
      'Transport': Colors.blue,
      'Food & Dining': Colors.orange,
      'Utilities': Colors.amber,
      'Communication': Colors.purple,
      'Shopping': Colors.pink,
      'Healthcare': Colors.red,
      'Education': Colors.indigo,
    };
    return colors[category] ?? Colors.grey;
  }

  String _getCategoryIcon(String category) {
    final icons = {
      'Groceries': '🛒',
      'Transport': '🚗',
      'Food & Dining': '🍽️',
      'Utilities': '⚡',
      'Communication': '📱',
      'Shopping': '🛍️',
      'Healthcare': '🏥',
      'Education': '📚',
    };
    return icons[category] ?? '📝';
  }
}