import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/app_provider.dart';
import '../models/budget.dart';

class BudgetScreen extends StatefulWidget {
  @override
  _BudgetScreenState createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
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
        title: Text('Budgets'),
        backgroundColor: Colors.blue[600],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'Active Budgets'),
            Tab(text: 'All Budgets'),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.add),
            onPressed: _showCreateBudgetDialog,
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildActiveBudgetsTab(),
          _buildAllBudgetsTab(),
        ],
      ),
    );
  }

  Widget _buildActiveBudgetsTab() {
    return Consumer<AppProvider>(
      builder: (context, provider, child) {
        final activeBudgets = provider.activeBudgets;
        
        if (activeBudgets.isEmpty) {
          return _buildEmptyState();
        }

        return ListView.builder(
          padding: EdgeInsets.all(16),
          itemCount: activeBudgets.length,
          itemBuilder: (context, index) {
            return _buildBudgetCard(activeBudgets[index]);
          },
        );
      },
    );
  }

  Widget _buildAllBudgetsTab() {
    return Consumer<AppProvider>(
      builder: (context, provider, child) {
        final budgets = provider.budgets;
        
        if (budgets.isEmpty) {
          return _buildEmptyState();
        }

        return ListView.builder(
          padding: EdgeInsets.all(16),
          itemCount: budgets.length,
          itemBuilder: (context, index) {
            return _buildBudgetCard(budgets[index]);
          },
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.account_balance, size: 64, color: Colors.grey),
          SizedBox(height: 16),
          Text(
            'No budgets created yet',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 8),
          Text(
            'Create your first budget to start tracking your spending',
            style: TextStyle(color: Colors.grey[600]),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _showCreateBudgetDialog,
            icon: Icon(Icons.add),
            label: Text('Create Budget'),
            style: ElevatedButton.styleFrom(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetCard(Budget budget) {
    final spentPercentage = budget.spentPercentage;
    final remainingAmount = budget.remainingAmount;
    
    Color statusColor;
    switch (budget.status) {
      case BudgetStatus.onTrack:
        statusColor = Colors.green;
        break;
      case BudgetStatus.nearLimit:
        statusColor = Colors.orange;
        break;
      case BudgetStatus.overBudget:
        statusColor = Colors.red;
        break;
      case BudgetStatus.upcoming:
        statusColor = Colors.blue;
        break;
      case BudgetStatus.expired:
        statusColor = Colors.grey;
        break;
    }

    return Card(
      margin: EdgeInsets.only(bottom: 16),
      elevation: 4,
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    budget.name,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        budget.statusText,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (value) => _handleBudgetAction(value, budget),
                      itemBuilder: (context) => [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            SizedBox(height: 8),
            
            // Period info
            Text(
              '${budget.periodText} • ${budget.formattedDateRange}',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
              ),
            ),
            SizedBox(height: 16),
            
            // Progress bar
            LinearProgressIndicator(
              value: spentPercentage.clamp(0.0, 1.0),
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
              minHeight: 8,
            ),
            SizedBox(height: 12),
            
            // Amount details
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Spent',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      budget.formattedSpentAmount,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      'Progress',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      '${(spentPercentage * 100).toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: statusColor,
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
                        color: Colors.grey[600],
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      budget.formattedRemainingAmount,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: remainingAmount >= 0 ? Colors.green : Colors.red,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            SizedBox(height: 12),
            
            // Budget details
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Budget: ${budget.formattedAmount}',
                  style: TextStyle(
                    color: Colors.grey[700],
                    fontSize: 14,
                  ),
                ),
                if (budget.daysRemaining > 0)
                  Text(
                    '${budget.daysRemaining} days left',
                    style: TextStyle(
                      color: Colors.grey[700],
                      fontSize: 14,
                    ),
                  ),
              ],
            ),
            
            // Categories
            if (budget.categories.isNotEmpty) ...[
              SizedBox(height: 8),
              Text(
                'Categories: ${budget.categories.join(', ')}',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _handleBudgetAction(String action, Budget budget) {
    switch (action) {
      case 'edit':
        _showEditBudgetDialog(budget);
        break;
      case 'delete':
        _showDeleteBudgetDialog(budget);
        break;
    }
  }

  void _showCreateBudgetDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return BudgetFormDialog();
      },
    ).then((_) {
      // Refresh budgets after dialog closes
      Provider.of<AppProvider>(context, listen: false).loadData();
    });
  }

  void _showEditBudgetDialog(Budget budget) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return BudgetFormDialog(budget: budget);
      },
    ).then((_) {
      // Refresh budgets after dialog closes
      Provider.of<AppProvider>(context, listen: false).loadData();
    });
  }

  void _showDeleteBudgetDialog(Budget budget) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Delete Budget'),
          content: Text('Are you sure you want to delete "${budget.name}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                if (budget.id != null) {
                  await Provider.of<AppProvider>(context, listen: false)
                      .deleteBudget(budget.id!);
                  
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Budget deleted')),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: Text('Delete'),
            ),
          ],
        );
      },
    );
  }
}

class BudgetFormDialog extends StatefulWidget {
  final Budget? budget;

  BudgetFormDialog({this.budget});

  @override
  _BudgetFormDialogState createState() => _BudgetFormDialogState();
}

class _BudgetFormDialogState extends State<BudgetFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  BudgetPeriod _selectedPeriod = BudgetPeriod.monthly;
  List<String> _selectedCategories = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.budget != null) {
      _nameController.text = widget.budget!.name;
      _amountController.text = widget.budget!.amount.toString();
      _selectedPeriod = widget.budget!.period;
      _selectedCategories = List.from(widget.budget!.categories);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.budget != null ? 'Edit Budget' : 'Create Budget'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Budget Name',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a budget name';
                  }
                  return null;
                },
              ),
              SizedBox(height: 16),
              
              TextFormField(
                controller: _amountController,
                decoration: InputDecoration(
                  labelText: 'Budget Amount (KSh)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter an amount';
                  }
                  final amount = double.tryParse(value);
                  if (amount == null || amount <= 0) {
                    return 'Please enter a valid amount';
                  }
                  return null;
                },
              ),
              SizedBox(height: 16),
              
              DropdownButtonFormField<BudgetPeriod>(
                value: _selectedPeriod,
                decoration: InputDecoration(
                  labelText: 'Budget Period',
                  border: OutlineInputBorder(),
                ),
                items: BudgetPeriod.values.map((period) {
                  return DropdownMenuItem(
                    value: period,
                    child: Text(period.name.toUpperCase()),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedPeriod = value!;
                  });
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _saveBudget,
          child: _isLoading
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.budget != null ? 'Update' : 'Create'),
        ),
      ],
    );
  }

  Future<void> _saveBudget() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final provider = Provider.of<AppProvider>(context, listen: false);
      final amount = double.parse(_amountController.text);
      
      Budget budget;
      if (widget.budget != null) {
        // Update existing budget
        budget = widget.budget!.copyWith(
          name: _nameController.text,
          amount: amount,
          period: _selectedPeriod,
          categories: _selectedCategories,
        );
        await provider.updateBudget(budget);
      } else {
        // Create new budget
        final now = DateTime.now();
        DateTime startDate, endDate;
        
        switch (_selectedPeriod) {
          case BudgetPeriod.daily:
            startDate = DateTime(now.year, now.month, now.day);
            endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
            break;
          case BudgetPeriod.weekly:
            final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
            startDate = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
            endDate = startDate.add(Duration(days: 6, hours: 23, minutes: 59, seconds: 59));
            break;
          case BudgetPeriod.monthly:
            startDate = DateTime(now.year, now.month, 1);
            endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
            break;
        }
        
        budget = Budget(
          name: _nameController.text,
          amount: amount,
          period: _selectedPeriod,
          startDate: startDate,
          endDate: endDate,
          categories: _selectedCategories,
        );
        
        await provider.addBudget(budget);
      }

      Navigator.pop(context);
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.budget != null 
                ? 'Budget updated successfully' 
                : 'Budget created successfully'
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error saving budget: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
}