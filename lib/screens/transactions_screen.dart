import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:animations/animations.dart';
import '../providers/app_provider.dart';
import '../models/transaction.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/animated_counter.dart';

class TransactionsScreen extends StatefulWidget {
  @override
  _TransactionsScreenState createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> with TickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late AnimationController _searchAnimationController;
  late AnimationController _filterAnimationController;
  late Animation<double> _searchAnimation;
  late Animation<double> _filterAnimation;
  
  String _searchQuery = '';
  String? _selectedCategory;
  TransactionType? _selectedType;
  DateTimeRange? _selectedDateRange;
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _searchAnimationController = AnimationController(
      duration: AppAnimations.medium,
      vsync: this,
    );
    _filterAnimationController = AnimationController(
      duration: AppAnimations.medium,
      vsync: this,
    );
    
    _searchAnimation = CurvedAnimation(
      parent: _searchAnimationController,
      curve: Curves.easeInOut,
    );
    _filterAnimation = CurvedAnimation(
      parent: _filterAnimationController,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _searchAnimationController.dispose();
    _filterAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      body: Consumer<AppProvider>(
        builder: (context, provider, child) {
          final filteredTransactions = _getFilteredTransactions(provider.transactions);
          
          return NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              return [
                SliverAppBar(
                  expandedHeight: 120,
                  floating: false,
                  pinned: true,
                  backgroundColor: AppTheme.mpesaGreen,
                  flexibleSpace: FlexibleSpaceBar(
                    title: Text(
                      'Transactions',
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
                  actions: [
                    AnimatedBuilder(
                      animation: _filterAnimation,
                      child: IconButton(
                        icon: Icon(Icons.filter_list_rounded),
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          _showFilterDialog();
                        },
                        tooltip: 'Filter',
                      ),
                      builder: (context, child) {
                        return Transform.rotate(
                          angle: _filterAnimation.value * 0.5,
                          child: child,
                        );
                      },
                    ),
                    IconButton(
                      icon: Icon(Icons.search_rounded),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        _toggleSearch();
                      },
                      tooltip: 'Search',
                    ),
                  ],
                ),
                if (_isSearching)
                  SliverToBoxAdapter(
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: Offset(0, -1),
                        end: Offset.zero,
                      ).animate(_searchAnimation),
                      child: _buildSearchBar(),
                    ),
                  ),
                if (_hasActiveFilters())
                  SliverToBoxAdapter(
                    child: _buildFilterChipsRow(),
                  ),
              ];
            },
            body: filteredTransactions.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    padding: EdgeInsets.all(AppSpacing.md),
                    itemCount: filteredTransactions.length,
                    itemBuilder: (context, index) {
                      return TweenAnimationBuilder<double>(
                        duration: Duration(milliseconds: 200 + (index * 50)),
                        tween: Tween(begin: 0.0, end: 1.0),
                        builder: (context, value, child) {
                          return Transform.translate(
                            offset: Offset(30 * (1 - value), 0),
                            child: Opacity(
                              opacity: value,
                              child: _buildTransactionCard(filteredTransactions[index]),
                            ),
                          );
                        },
                      );
                    },
                  ),
          );
        },
      ),
    );
  }

  List<MpesaTransaction> _getFilteredTransactions(List<MpesaTransaction> transactions) {
    List<MpesaTransaction> filtered = transactions;

    // Filter by search query
    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where((transaction) {
        return transaction.description.toLowerCase().contains(_searchQuery.toLowerCase()) ||
               transaction.category.toLowerCase().contains(_searchQuery.toLowerCase());
      }).toList();
    }

    // Filter by category
    if (_selectedCategory != null) {
      filtered = filtered.where((transaction) {
        return transaction.category == _selectedCategory;
      }).toList();
    }

    // Filter by type
    if (_selectedType != null) {
      filtered = filtered.where((transaction) {
        return transaction.type == _selectedType;
      }).toList();
    }

    // Filter by date range
    if (_selectedDateRange != null) {
      filtered = filtered.where((transaction) {
        return transaction.date.isAfter(_selectedDateRange!.start.subtract(Duration(days: 1))) &&
               transaction.date.isBefore(_selectedDateRange!.end.add(Duration(days: 1)));
      }).toList();
    }

    return filtered;
  }

  bool _hasActiveFilters() {
    return _selectedCategory != null || 
           _selectedType != null || 
           _selectedDateRange != null;
  }

  List<Widget> _buildFilterChips() {
    List<Widget> chips = [];

    if (_selectedCategory != null) {
      chips.add(
        Chip(
          label: Text(_selectedCategory!),
          deleteIcon: Icon(Icons.close, size: 16),
          onDeleted: () {
            setState(() {
              _selectedCategory = null;
            });
          },
        ),
      );
      chips.add(SizedBox(width: 8));
    }

    if (_selectedType != null) {
      chips.add(
        Chip(
          label: Text(_selectedType!.name.toUpperCase()),
          deleteIcon: Icon(Icons.close, size: 16),
          onDeleted: () {
            setState(() {
              _selectedType = null;
            });
          },
        ),
      );
      chips.add(SizedBox(width: 8));
    }

    if (_selectedDateRange != null) {
      chips.add(
        Chip(
          label: Text(
            '${DateFormat('dd/MM').format(_selectedDateRange!.start)} - ${DateFormat('dd/MM').format(_selectedDateRange!.end)}',
          ),
          deleteIcon: Icon(Icons.close, size: 16),
          onDeleted: () {
            setState(() {
              _selectedDateRange = null;
            });
          },
        ),
      );
      chips.add(SizedBox(width: 8));
    }

    return chips;
  }


  Widget _buildTransactionCard(MpesaTransaction transaction) {
    return Card(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: transaction.type == TransactionType.income
              ? Colors.green.withOpacity(0.2)
              : Colors.red.withOpacity(0.2),
          child: Text(
            transaction.categoryIcon,
            style: TextStyle(fontSize: 20),
          ),
        ),
        title: Text(
          transaction.description,
          style: TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(transaction.category),
            Text(
              transaction.formattedDate,
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${transaction.type == TransactionType.income ? '+' : '-'}${transaction.formattedAmount}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: transaction.type == TransactionType.income
                    ? Colors.green
                    : Colors.red,
                fontSize: 16,
              ),
            ),
            if (transaction.balance > 0)
              Text(
                'Bal: ${transaction.formattedBalance}',
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey[600],
                ),
              ),
          ],
        ),
        onTap: () => _showTransactionDetails(transaction),
      ),
    );
  }


  void _showTransactionDetails(MpesaTransaction transaction) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Transaction Details'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Amount', transaction.formattedAmount),
              _buildDetailRow('Type', transaction.type.name.toUpperCase()),
              _buildDetailRow('Category', transaction.category),
              _buildDetailRow('Date', transaction.formattedDate),
              _buildDetailRow('Description', transaction.description),
              if (transaction.reference.isNotEmpty)
                _buildDetailRow('Reference', transaction.reference),
              if (transaction.balance > 0)
                _buildDetailRow('Balance', transaction.formattedBalance),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  void _toggleSearch() {
    setState(() {
      _isSearching = !_isSearching;
    });
    
    if (_isSearching) {
      _searchAnimationController.forward();
    } else {
      _searchAnimationController.reverse();
      _searchController.clear();
      _searchQuery = '';
    }
  }

  Widget _buildSearchBar() {
    return Container(
      padding: EdgeInsets.all(AppSpacing.md),
      color: Theme.of(context).colorScheme.background,
      child: TextField(
        controller: _searchController,
        autofocus: true,
        decoration: InputDecoration(
          hintText: 'Search transactions...',
          prefixIcon: Icon(Icons.search_rounded),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.clear_rounded),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    _searchController.clear();
                    setState(() {
                      _searchQuery = '';
                    });
                  },
                )
              : null,
        ),
        onChanged: (value) {
          setState(() {
            _searchQuery = value;
          });
        },
      ),
    );
  }

  Widget _buildFilterChipsRow() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      color: Theme.of(context).colorScheme.background,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _buildFilterChips(),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    if (_searchQuery.isNotEmpty) {
      return SearchEmptyState(
        searchQuery: _searchQuery,
        onClearSearch: () {
          _searchController.clear();
          setState(() {
            _searchQuery = '';
          });
        },
      );
    }
    
    return NoTransactionsEmptyState(
      onSyncSms: () {
        HapticFeedback.lightImpact();
        // Trigger SMS sync from provider
        Provider.of<AppProvider>(context, listen: false).refresh();
      },
    );
  }

  Widget _buildEnhancedTransactionCard(MpesaTransaction transaction, int index) {
    final isIncome = transaction.type == TransactionType.income;
    final amountColor = isIncome ? AppTheme.successColor : AppTheme.errorColor;
    
    return OpenContainer(
      transitionDuration: AppAnimations.medium,
      closedElevation: 2,
      closedShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.borderRadius),
      ),
      closedColor: Theme.of(context).cardColor,
      openColor: Theme.of(context).colorScheme.background,
      closedBuilder: (context, action) => AnimatedCard(
        margin: EdgeInsets.only(bottom: AppSpacing.md),
        onTap: action,
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: amountColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  transaction.categoryIcon,
                  style: TextStyle(fontSize: 20),
                ),
              ),
            ),
            SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction.description,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          transaction.category,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                          ),
                        ),
                      ),
                      SizedBox(width: AppSpacing.sm),
                      Text(
                        transaction.shortDate,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                AnimatedMoneyCounter(
                  amount: transaction.amount,
                  prefix: isIncome ? '+' : '-',
                  showCurrency: false,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: amountColor,
                  ),
                ),
                if (transaction.balance > 0) ...[
                  SizedBox(height: 2),
                  Text(
                    'Bal: ${transaction.formattedBalance}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
      openBuilder: (context, action) => _TransactionDetailsScreen(transaction: transaction),
    );
  }

  void _showFilterDialog() {
    _filterAnimationController.forward().then((_) {
      _filterAnimationController.reverse();
    });
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.borderRadius),
          ),
          title: Row(
            children: [
              Icon(Icons.filter_list_rounded, color: AppTheme.mpesaGreen),
              SizedBox(width: AppSpacing.sm),
              Text('Filter Transactions'),
            ],
          ),
          content: StatefulBuilder(
            builder: (context, setDialogState) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Category filter
                    DropdownButtonFormField<String>(
                      value: _selectedCategory,
                      decoration: InputDecoration(
                        labelText: 'Category',
                        prefixIcon: Icon(Icons.category_rounded),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: null, 
                          child: Text('All Categories'),
                        ),
                        ...Provider.of<AppProvider>(context, listen: false)
                            .categories
                            .map((category) => DropdownMenuItem(
                                  value: category.name,
                                  child: Text(category.name),
                                )),
                      ],
                      onChanged: (value) {
                        setDialogState(() {
                          _selectedCategory = value;
                        });
                      },
                    ),
                    SizedBox(height: AppSpacing.md),
                    
                    // Type filter
                    DropdownButtonFormField<TransactionType>(
                      value: _selectedType,
                      decoration: InputDecoration(
                        labelText: 'Type',
                        prefixIcon: Icon(Icons.swap_horiz_rounded),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: null, 
                          child: Text('All Types'),
                        ),
                        DropdownMenuItem(
                          value: TransactionType.income, 
                          child: Row(
                            children: [
                              Icon(Icons.trending_up, color: AppTheme.successColor, size: 16),
                              SizedBox(width: AppSpacing.sm),
                              Text('Income'),
                            ],
                          ),
                        ),
                        DropdownMenuItem(
                          value: TransactionType.expense, 
                          child: Row(
                            children: [
                              Icon(Icons.trending_down, color: AppTheme.errorColor, size: 16),
                              SizedBox(width: AppSpacing.sm),
                              Text('Expense'),
                            ],
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setDialogState(() {
                          _selectedType = value;
                        });
                      },
                    ),
                  ],
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                  _selectedType = null;
                  _selectedDateRange = null;
                });
                Navigator.pop(context);
                HapticFeedback.lightImpact();
              },
              child: Text('Clear All'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                setState(() {});
                Navigator.pop(context);
                HapticFeedback.lightImpact();
              },
              child: Text('Apply'),
            ),
          ],
        );
      },
    );
  }
}

class _TransactionDetailsScreen extends StatelessWidget {
  final MpesaTransaction transaction;

  const _TransactionDetailsScreen({required this.transaction});

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TransactionType.income;
    final amountColor = isIncome ? AppTheme.successColor : AppTheme.errorColor;
    
    return Scaffold(
      appBar: AppBar(
        title: Text('Transaction Details'),
        backgroundColor: AppTheme.mpesaGreen,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Amount display
            Center(
              child: Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: amountColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        transaction.categoryIcon,
                        style: TextStyle(fontSize: 32),
                      ),
                    ),
                  ),
                  SizedBox(height: AppSpacing.md),
                  Text(
                    '${isIncome ? '+' : '-'}${transaction.formattedAmount}',
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: amountColor,
                    ),
                  ),
                  SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: amountColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      transaction.type.name.toUpperCase(),
                      style: TextStyle(
                        color: amountColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: AppSpacing.xl),
            
            // Transaction details
            Card(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Details',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: AppSpacing.md),
                    _buildDetailRow(context, 'Description', transaction.description),
                    _buildDetailRow(context, 'Category', transaction.category),
                    _buildDetailRow(context, 'Date', transaction.formattedDate),
                    if (transaction.reference.isNotEmpty)
                      _buildDetailRow(context, 'Reference', transaction.reference),
                    if (transaction.balance > 0)
                      _buildDetailRow(context, 'Balance', transaction.formattedBalance),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(BuildContext context, String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}