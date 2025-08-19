import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:animations/animations.dart';
import '../providers/app_provider.dart';
import '../models/budget.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_card.dart';
import '../widgets/gradient_card.dart';
import '../widgets/animated_progress_indicator.dart';
import '../widgets/empty_state.dart';
import '../widgets/animated_counter.dart';

class BudgetScreen extends StatefulWidget {
  @override
  _BudgetScreenState createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> with TickerProviderStateMixin {
  late TabController _tabController;
  late AnimationController _fabAnimationController;
  late Animation<double> _fabAnimation;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fabAnimationController = AnimationController(
      duration: AppAnimations.medium,
      vsync: this,
    );
    _fabAnimation = CurvedAnimation(
      parent: _fabAnimationController,
      curve: Curves.easeInOut,
    );
    _fabAnimationController.forward();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _fabAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverAppBar(
              expandedHeight: 120,
              floating: false,
              pinned: true,
              backgroundColor: AppTheme.mpesaGreen,
              flexibleSpace: FlexibleSpaceBar(
                title: Text(
                  'Budgets',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                background: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppTheme.mpesaGreen, AppTheme.mpesaDarkGreen],
                    ),
                  ),
                ),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickyTabBarDelegate(
                TabBar(
                  controller: _tabController,
                  labelColor: AppTheme.mpesaGreen,
                  unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  indicatorColor: AppTheme.mpesaGreen,
                  indicatorWeight: 3,
                  labelStyle: TextStyle(fontWeight: FontWeight.w600),
                  tabs: [
                    Tab(
                      icon: Icon(Icons.account_balance_wallet_rounded),
                      text: 'Active',
                    ),
                    Tab(
                      icon: Icon(Icons.list_alt_rounded),
                      text: 'All Budgets',
                    ),
                  ],
                ),
              ),
            ),
          ];
        },
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildActiveBudgetsTab(),
            _buildAllBudgetsTab(),
          ],
        ),
      ),
      floatingActionButton: ScaleTransition(
        scale: _fabAnimation,
        child: FloatingActionButton.extended(
          onPressed: () {
            HapticFeedback.lightImpact();
            _showCreateBudgetDialog();
          },
          icon: Icon(Icons.add_rounded),
          label: Text('Create Budget'),
          backgroundColor: AppTheme.mpesaGreen,
          foregroundColor: Colors.white,
        ),
      ),
    );
  }

  Widget _buildActiveBudgetsTab() {
    return Consumer<AppProvider>(
      builder: (context, provider, child) {
        final activeBudgets = provider.activeBudgets;
        
        if (activeBudgets.isEmpty) {
          return NoBudgetsEmptyState(
            onCreateBudget: () {
              HapticFeedback.lightImpact();
              _showCreateBudgetDialog();
            },
          );
        }

        return ListView.builder(
          padding: EdgeInsets.all(AppSpacing.md),
          itemCount: activeBudgets.length,
          itemBuilder: (context, index) {
            return TweenAnimationBuilder<double>(
              duration: Duration(milliseconds: 300 + (index * 100)),
              tween: Tween(begin: 0.0, end: 1.0),
              builder: (context, value, child) {
                return Transform.translate(
                  offset: Offset(0, 30 * (1 - value)),
                  child: Opacity(
                    opacity: value,
                    child: _buildBudgetCard(activeBudgets[index]),
                  ),
                );
              },
            );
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
          return NoBudgetsEmptyState(
            onCreateBudget: () {
              HapticFeedback.lightImpact();
              _showCreateBudgetDialog();
            },
          );
        }

        return ListView.builder(
          padding: EdgeInsets.all(AppSpacing.md),
          itemCount: budgets.length,
          itemBuilder: (context, index) {
            return TweenAnimationBuilder<double>(
              duration: Duration(milliseconds: 200 + (index * 50)),
              tween: Tween(begin: 0.0, end: 1.0),
              builder: (context, value, child) {
                return Transform.translate(
                  offset: Offset(20 * (1 - value), 0),
                  child: Opacity(
                    opacity: value,
                    child: _buildBudgetCard(budgets[index]),
                  ),
                );
              },
            );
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

  Widget _buildEnhancedBudgetCard(Budget budget, int index) {
    final spentPercentage = budget.spentPercentage;
    final remainingAmount = budget.remainingAmount;
    
    Color statusColor;
    switch (budget.status) {
      case BudgetStatus.onTrack:
        statusColor = AppTheme.successColor;
        break;
      case BudgetStatus.nearLimit:
        statusColor = AppTheme.warningColor;
        break;
      case BudgetStatus.overBudget:
        statusColor = AppTheme.errorColor;
        break;
      case BudgetStatus.upcoming:
        statusColor = AppTheme.infoColor;
        break;
      case BudgetStatus.expired:
        statusColor = AppTheme.secondaryText;
        break;
    }

    return AnimatedCard(
      margin: EdgeInsets.only(bottom: AppSpacing.md),
      onTap: () {
        HapticFeedback.selectionClick();
        _showBudgetDetailsDialog(budget);
      },
      enableScaleAnimation: true,
      enableGlow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with title and status
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _getBudgetIcon(budget.status),
                  color: statusColor,
                  size: 24,
                ),
              ),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      budget.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${budget.periodText} • ${budget.formattedDateRange}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  budget.statusText,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.lg),
          
          // Progress indicator with enhanced animation
          AnimatedLinearProgressIndicator(
            value: spentPercentage.clamp(0.0, 1.0),
            progressColor: statusColor,
            backgroundColor: Theme.of(context).colorScheme.surface,
            height: 8,
            showPercentage: false,
            animationDuration: Duration(milliseconds: 1000 + (index * 200)),
          ),
          SizedBox(height: AppSpacing.md),
          
          // Amount details with animated counters
          Row(
            children: [
              Expanded(
                child: _buildStatColumn(
                  'Spent',
                  budget.spentAmount,
                  statusColor,
                ),
              ),
              Container(
                width: 1,
                height: 40,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
              ),
              Expanded(
                child: _buildStatColumn(
                  'Budget',
                  budget.amount,
                  Theme.of(context).colorScheme.primary,
                ),
              ),
              Container(
                width: 1,
                height: 40,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
              ),
              Expanded(
                child: _buildStatColumn(
                  'Remaining',
                  remainingAmount,
                  remainingAmount >= 0 ? AppTheme.successColor : AppTheme.errorColor,
                ),
              ),
            ],
          ),
          
          // Additional info
          if (budget.categories.isNotEmpty) ...[
            SizedBox(height: AppSpacing.md),
            Container(
              padding: EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.category_rounded,
                    size: 16,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Categories: ${budget.categories.join(', ')}',
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
          
          if (budget.daysRemaining > 0) ...[
            SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                ),
                SizedBox(width: AppSpacing.sm),
                Text(
                  '${budget.daysRemaining} days remaining',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatColumn(String label, double amount, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
          ),
        ),
        SizedBox(height: AppSpacing.xs),
        AnimatedMoneyCounter(
          amount: amount,
          showCurrency: false,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  IconData _getBudgetIcon(BudgetStatus status) {
    switch (status) {
      case BudgetStatus.onTrack:
        return Icons.check_circle_rounded;
      case BudgetStatus.nearLimit:
        return Icons.warning_rounded;
      case BudgetStatus.overBudget:
        return Icons.error_rounded;
      case BudgetStatus.upcoming:
        return Icons.schedule_rounded;
      case BudgetStatus.expired:
        return Icons.history_rounded;
    }
  }

  void _showBudgetDetailsDialog(Budget budget) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.borderRadius),
        ),
        title: Row(
          children: [
            Icon(
              _getBudgetIcon(budget.status),
              color: _getStatusColor(budget.status),
            ),
            SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                budget.name,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('Period', budget.periodText),
            _buildDetailRow('Date Range', budget.formattedDateRange),
            _buildDetailRow('Budget Amount', budget.formattedAmount),
            _buildDetailRow('Spent Amount', budget.formattedSpentAmount),
            _buildDetailRow('Remaining', budget.formattedRemainingAmount),
            _buildDetailRow('Status', budget.statusText),
            if (budget.categories.isNotEmpty)
              _buildDetailRow('Categories', budget.categories.join(', ')),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // TODO: Implement edit budget dialog
            },
            child: Text('Edit'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(BudgetStatus status) {
    switch (status) {
      case BudgetStatus.onTrack:
        return AppTheme.successColor;
      case BudgetStatus.nearLimit:
        return AppTheme.warningColor;
      case BudgetStatus.overBudget:
        return AppTheme.errorColor;
      case BudgetStatus.upcoming:
        return AppTheme.infoColor;
      case BudgetStatus.expired:
        return AppTheme.secondaryText;
    }
  }
}

class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  const _StickyTabBarDelegate(this.tabBar);

  final TabBar tabBar;

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: Theme.of(context).colorScheme.background,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_StickyTabBarDelegate oldDelegate) {
    return tabBar != oldDelegate.tabBar;
  }
}