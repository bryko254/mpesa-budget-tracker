import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/app_provider.dart';
import '../models/transaction.dart';

class TransactionsScreen extends StatefulWidget {
  @override
  _TransactionsScreenState createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedCategory;
  TransactionType? _selectedType;
  DateTimeRange? _selectedDateRange;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Transactions'),
        backgroundColor: Colors.blue[600],
        actions: [
          IconButton(
            icon: Icon(Icons.filter_list),
            onPressed: _showFilterDialog,
          ),
        ],
      ),
      body: Consumer<AppProvider>(
        builder: (context, provider, child) {
          final filteredTransactions = _getFilteredTransactions(provider.transactions);
          
          return Column(
            children: [
              // Search bar
              Container(
                padding: EdgeInsets.all(16),
                color: Colors.white,
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search transactions...',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.clear),
                            onPressed: () {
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
              ),
              
              // Filter chips
              if (_hasActiveFilters())
                Container(
                  height: 50,
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: _buildFilterChips(),
                  ),
                ),
              
              // Transactions list
              Expanded(
                child: filteredTransactions.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        itemCount: filteredTransactions.length,
                        itemBuilder: (context, index) {
                          final transaction = filteredTransactions[index];
                          return _buildTransactionCard(transaction);
                        },
                      ),
              ),
            ],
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

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.receipt_long, size: 64, color: Colors.grey),
          SizedBox(height: 16),
          Text(
            'No transactions found',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 8),
          Text(
            'Try adjusting your filters or sync SMS messages',
            style: TextStyle(color: Colors.grey[600]),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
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

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Filter Transactions'),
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
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem(value: null, child: Text('All Categories')),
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
                    SizedBox(height: 16),
                    
                    // Type filter
                    DropdownButtonFormField<TransactionType>(
                      value: _selectedType,
                      decoration: InputDecoration(
                        labelText: 'Type',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem(value: null, child: Text('All Types')),
                        DropdownMenuItem(value: TransactionType.income, child: Text('Income')),
                        DropdownMenuItem(value: TransactionType.expense, child: Text('Expense')),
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
              },
              child: Text('Apply'),
            ),
          ],
        );
      },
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
}