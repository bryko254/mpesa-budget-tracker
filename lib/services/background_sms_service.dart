import 'package:another_telephony/telephony.dart';
import 'package:intl/intl.dart';
import '../database/database_helper.dart';
import '../services/mpesa_parser.dart';
import '../models/transaction.dart';

class BackgroundSmsService {
  static final BackgroundSmsService _instance = BackgroundSmsService._internal();
  static BackgroundSmsService get instance => _instance;
  
  BackgroundSmsService._internal();

  final Telephony _telephony = Telephony.instance;
  final DatabaseHelper _db = DatabaseHelper();
  bool _isListening = false;

  /// Start listening for incoming SMS messages in the background
  Future<void> startListening() async {
    if (_isListening) return;

    try {
      // Check if we have SMS permissions
      bool? hasPermissions = await _telephony.requestSmsPermissions;
      if (hasPermissions != true) {
        print('SMS permissions not granted');
        return;
      }

      // Start listening for incoming SMS
      _telephony.listenIncomingSms(
        onNewMessage: _handleNewSmsMessage,
        onBackgroundMessage: _handleBackgroundSmsMessage,
        listenInBackground: true,
      );

      _isListening = true;
      print('Background SMS service started');
    } catch (e) {
      print('Error starting background SMS service: $e');
    }
  }

  /// Stop listening for SMS messages
  void stopListening() {
    _isListening = false;
    print('Background SMS service stopped');
  }

  /// Handle new SMS message when app is in foreground
  void _handleNewSmsMessage(SmsMessage message) async {
    print('New SMS received: ${message.address}');
    await _processMpesaMessage(message);
  }

  /// Handle new SMS message when app is in background
  static void _handleBackgroundSmsMessage(SmsMessage message) async {
    print('Background SMS received: ${message.address}');
    
    // Create a new instance for background processing
    final service = BackgroundSmsService._internal();
    await service._processMpesaMessage(message);
  }

  /// Process M-Pesa SMS message
  Future<void> _processMpesaMessage(SmsMessage message) async {
    try {
      // Only process M-Pesa messages
      if (message.address != 'MPESA' && message.address != 'M-PESA') {
        return;
      }

      print('Processing M-Pesa message: ${message.body}');

      // Parse the M-Pesa message
      final mpesaTransaction = MpesaParser.parseMessage(message);
      if (mpesaTransaction == null) {
        print('Failed to parse M-Pesa message');
        return;
      }

      // Check if transaction already exists
      final existingTransactions = await _db.getTransactions(limit: 100);
      
      // Look for duplicate by reference or date+amount
      final isDuplicate = existingTransactions.any((existing) =>
          (existing.reference.isNotEmpty && 
           existing.reference == mpesaTransaction.reference) ||
          (existing.date.isAtSameMomentAs(mpesaTransaction.date) && 
           existing.amount == mpesaTransaction.amount));

      if (isDuplicate) {
        print('Duplicate M-Pesa transaction ignored');
        return;
      }

      // Save the new transaction
      await _db.insertTransaction(mpesaTransaction);
      print('New M-Pesa transaction saved: ${mpesaTransaction.description}');

      // Send notification about new transaction
      await _sendTransactionNotification(mpesaTransaction);

      // Check for budget alerts
      await _checkAndSendBudgetAlerts(mpesaTransaction);

    } catch (e) {
      print('Error processing M-Pesa message: $e');
    }
  }

  /// Send notification about new transaction
  Future<void> _sendTransactionNotification(MpesaTransaction transaction) async {
    try {
      // For now, just print the notification
      // In a real app, you would use a notification plugin like flutter_local_notifications
      String title = 'New M-Pesa Transaction';
      String body = '${transaction.type == TransactionType.income ? 'Received' : 'Spent'} '
                   '${transaction.formattedAmount} - ${transaction.description}';
      
      print('NOTIFICATION: $title - $body');
      
      // TODO: Implement actual push notifications
      // await _showNotification(title, body, transaction);
    } catch (e) {
      print('Error sending transaction notification: $e');
    }
  }

  /// Check for budget alerts and send notifications
  Future<void> _checkAndSendBudgetAlerts(MpesaTransaction transaction) async {
    try {
      if (transaction.type != TransactionType.expense) return;

      // Get active budgets for the transaction date
      final activeBudgets = await _db.getActiveBudgetsForDate(transaction.date);
      
      for (final budget in activeBudgets) {
        // Check if transaction category is in budget categories (if specified)
        if (budget.categories.isNotEmpty && 
            !budget.categories.contains(transaction.category)) {
          continue;
        }

        // Calculate current spending for this budget
        final currentSpending = await _calculateBudgetSpending(budget);
        final spentPercentage = currentSpending / budget.amount;

        String? alertMessage;
        
        if (spentPercentage >= 1.0) {
          // Over budget
          final overAmount = currentSpending - budget.amount;
          alertMessage = 'Budget Alert: You have exceeded your ${budget.name} '
                        'by KSh ${NumberFormat('#,##0.00').format(overAmount)}';
        } else if (spentPercentage >= 0.8) {
          // Near limit (80% threshold)
          alertMessage = 'Budget Warning: You have used '
                        '${(spentPercentage * 100).toStringAsFixed(1)}% '
                        'of your ${budget.name}';
        }

        if (alertMessage != null) {
          print('BUDGET ALERT: $alertMessage');
          // TODO: Implement actual push notifications
          // await _showBudgetAlert(alertMessage, budget);
        }
      }
    } catch (e) {
      print('Error checking budget alerts: $e');
    }
  }

  /// Calculate current spending for a budget
  Future<double> _calculateBudgetSpending(budget) async {
    final transactions = await _db.getTransactions(
      type: TransactionType.expense,
      startDate: budget.startDate,
      endDate: budget.endDate,
    );

    double totalSpent = 0.0;
    for (var transaction in transactions) {
      if (budget.categories.isEmpty || 
          budget.categories.contains(transaction.category)) {
        totalSpent += transaction.amount;
      }
    }

    return totalSpent;
  }

  /// Check if service is currently listening
  bool get isListening => _isListening;

  /// Get background message handler for telephony plugin
  static Function get backgroundMessageHandler => _handleBackgroundSmsMessage;
}