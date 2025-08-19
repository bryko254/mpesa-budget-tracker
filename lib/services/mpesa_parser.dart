import 'package:intl/intl.dart';
import 'package:another_telephony/telephony.dart';
import '../models/transaction.dart';

enum MpesaTransactionType {
  sent,
  received,
  withdrawal,
  payment,
  paybill,
  buygoods,
  airtimePurchase,
  bundlePurchase,
  fuliza,
  unknown,
}

class MpesaParser {
  static final NumberFormat _currencyFormat = NumberFormat('#,##0.00');
  
  /// Parse M-Pesa SMS message and extract transaction data
  static List<MpesaTransaction> parseMessage(SmsMessage smsMessage) {
    try {
      String body = smsMessage.body?.toLowerCase() ?? '';
      DateTime date = DateTime.fromMillisecondsSinceEpoch(smsMessage.date ?? 0);
      
      if (body.isEmpty) return [];
      
      // Check if this looks like an M-Pesa message by content
      if (!_isMpesaMessage(body)) {
        return [];
      }
      
      // Determine transaction type and parse accordingly
      if (body.contains('fuliza')) {
        return _parseFuliza(body, date, smsMessage);
      } else 
      if (body.contains('airtime') || body.contains('bought') && (body.contains('airtime') || body.contains('ksh') && body.contains('of airtime'))) {
        final transaction = _parseAirtimePurchase(body, date, smsMessage);
        return transaction != null ? [transaction] : [];
      } else if (body.contains('bundles') || body.contains('bundle') || body.contains('data bundle') || (body.contains('paid to') && body.contains('safaricom bundles'))) {
        final transaction = _parseBundlePurchase(body, date, smsMessage);
        return transaction != null ? [transaction] : [];
      } else if (body.contains('withdraw') || body.contains('cash withdrawal')) {
        final transaction = _parseWithdrawal(body, date, smsMessage);
        return transaction != null ? [transaction] : [];
      } else if (body.contains('paybill') || body.contains('pay bill')) {
        final transaction = _parsePaybill(body, date, smsMessage);
        return transaction != null ? [transaction] : [];
      } else if (
          body.contains('buy goods') ||
          body.contains('buygoods') ||
          body.contains('till no') ||
          RegExp(r'paid\s+to\s+.+?\s+\d{4,}').hasMatch(body)
        ) {
        final transaction = _parseBuyGoods(body, date, smsMessage);
        return transaction != null ? [transaction] : [];
      } else if (body.contains('paid to') || body.contains('payment')) {
        final transaction = _parsePayment(body, date, smsMessage);
        return transaction != null ? [transaction] : [];
      } else if (body.contains('sent to') || body.contains('send money')) {
        final transaction = _parseSentMoney(body, date, smsMessage);
        return transaction != null ? [transaction] : [];
      } else if (body.contains('received') || body.contains('you have received')) {
        final transaction = _parseReceivedMoney(body, date, smsMessage);
        return transaction != null ? [transaction] : [];
      }
      
      // Generic fallback: handle simple "ksh ... sent/paid to ..." patterns
      RegExp genericExpense = RegExp(
        r'ksh([\d,]+\.?\d*)\s+(?:sent|paid)\s+to\s+(.+?)(?:\s+on|\.|$)',
        caseSensitive: false,
      );
      Match? g = genericExpense.firstMatch(body);
      if (g != null) {
        double amount = _parseAmount(g.group(1));
        String merchant = (g.group(2) ?? '').trim();
        double balance = _extractBalance(body);
        String reference = _extractReference(body);
        return [MpesaTransaction(
          id: null,
          amount: amount,
          type: TransactionType.expense,
          mpesaType: MpesaTransactionType.payment,
          description: 'Payment to $merchant',
          date: date,
          reference: reference,
          balance: balance,
          category: suggestCategory(merchant.isNotEmpty ? merchant : 'payment'),
        )];
      }

      return [];
    } catch (e) {
      print('Error parsing M-Pesa message: $e');
      return [];
    }
  }

  /// Check if message body looks like an M-Pesa message by content
  static bool _isMpesaMessage(String body) {
    // Look for M-Pesa related keywords that indicate this is likely an M-Pesa message
    final mpesaIndicators = [
      'confirmed',
      'm-pesa',
      'mpesa',
      'fuliza',
      'ksh',
      'transaction',
      'balance',
      'sent to',
      'received from',
      'paid to',
      'withdrawal',
      'paybill',
      'buy goods',
      'airtime',
      'bundles',
      'safaricom',
    ];
    
    return mpesaIndicators.any((indicator) => body.contains(indicator));
  }

  /// Parse Fuliza messages
  static List<MpesaTransaction> _parseFuliza(String body, DateTime date, SmsMessage smsMessage) {
    // Examples:
    // "Confirmed. Fuliza M-PESA amount is Ksh 205.00. Access Fee charged Ksh 2.05. Total Fuliza M-PESA outstanding amount is Ksh 1567.32"
    final amountPattern = RegExp(r'fuliza\s+m-pesa\s+amount\s+is\s+ksh\s*([\d,]+\.?\d*)', caseSensitive: false);
    final feePattern = RegExp(r'access\s+fee\s+charged\s+ksh\s*([\d,]+\.?\d*)', caseSensitive: false);
    final outstandingPattern = RegExp(r'outstanding\s+amount\s+is\s+ksh\s*([\d,]+\.?\d*)', caseSensitive: false);

    final amountMatch = amountPattern.firstMatch(body);
    final feeMatch = feePattern.firstMatch(body);
    final outstandingMatch = outstandingPattern.firstMatch(body);

    if (amountMatch == null && feeMatch == null) {
      return [];
    }

    final double fulizaAmount = _parseAmount(amountMatch?.group(1));
    final double accessFee = _parseAmount(feeMatch?.group(1));
    final double outstanding = _parseAmount(outstandingMatch?.group(1));

    final double balance = _extractBalance(body);
    final String reference = _extractReference(body);
    
    List<MpesaTransaction> transactions = [];

    // Create transaction for Fuliza amount (income - money received from Fuliza)
    if (fulizaAmount > 0.0) {
      transactions.add(MpesaTransaction(
        id: null,
        amount: fulizaAmount,
        type: TransactionType.income,
        mpesaType: MpesaTransactionType.fuliza,
        description: 'Fuliza M-PESA amount received',
        date: date,
        reference: reference,
        balance: balance,
        category: 'Fuliza/Loans',
        subType: 'Fuliza Amount',
      ));
    }

    // Create transaction for access fee (expense)
    if (accessFee > 0.0) {
      transactions.add(MpesaTransaction(
        id: null,
        amount: accessFee,
        type: TransactionType.expense,
        mpesaType: MpesaTransactionType.fuliza,
        description: 'Fuliza access fee',
        date: date,
        reference: reference + '_fee',
        balance: balance,
        category: 'Fees/Charges',
        subType: 'Access Fee',
      ));
    }

    return transactions;
  }
  
  /// Parse "sent to" messages
  static MpesaTransaction? _parseSentMoney(String body, DateTime date, SmsMessage smsMessage) {
    // Pattern: "confirmed. ksh1,500.00 sent to john doe 0722123456 on 15/12/21 at 2:30 pm. m-pesa balance is ksh12,345.67"
    RegExp pattern = RegExp(
      r'ksh([\d,]+\.?\d*)\s+sent\s+to\s+(.+?)\s+(\d{10})',
      caseSensitive: false
    );
    
    Match? match = pattern.firstMatch(body);
    if (match == null) return null;
    
    double amount = _parseAmount(match.group(1));
    String recipient = match.group(2)?.trim() ?? '';
    String phone = match.group(3) ?? '';
    double balance = _extractBalance(body);
    String reference = _extractReference(body);
    
    return MpesaTransaction(
      id: null,
      amount: amount,
      type: TransactionType.expense,
      mpesaType: MpesaTransactionType.sent,
      description: 'Sent to $recipient ($phone)',
      date: date,
      reference: reference,
      balance: balance,
      category: 'Money Transfer',
    );
  }
  
  /// Parse "received" messages
  static MpesaTransaction? _parseReceivedMoney(String body, DateTime date, SmsMessage smsMessage) {
    // Pattern: "confirmed. you have received ksh2,000.00 from jane smith 0733987654 on 15/12/21 at 3:45 pm"
    RegExp pattern = RegExp(
      r'received\s+ksh([\d,]+\.?\d*)\s+from\s+(.+?)\s+(\d{10})',
      caseSensitive: false
    );
    
    Match? match = pattern.firstMatch(body);
    if (match == null) return null;
    
    double amount = _parseAmount(match.group(1));
    String sender = match.group(2)?.trim() ?? '';
    String phone = match.group(3) ?? '';
    double balance = _extractBalance(body);
    String reference = _extractReference(body);
    
    return MpesaTransaction(
      id: null,
      amount: amount,
      type: TransactionType.income,
      mpesaType: MpesaTransactionType.received,
      description: 'Received from $sender ($phone)',
      date: date,
      reference: reference,
      balance: balance,
      category: 'Money Transfer',
    );
  }
  
  /// Parse withdrawal messages
  static MpesaTransaction? _parseWithdrawal(String body, DateTime date, SmsMessage smsMessage) {
    // Pattern: "confirmed. ksh500.00 cash withdrawal from agent john's shop on 15/12/21 at 4:20 pm"
    RegExp pattern = RegExp(
      r'ksh([\d,]+\.?\d*)\s+cash\s+withdrawal\s+from\s+(.+?)\s+on',
      caseSensitive: false
    );
    
    Match? match = pattern.firstMatch(body);
    if (match == null) return null;
    
    double amount = _parseAmount(match.group(1));
    String agent = match.group(2)?.trim() ?? '';
    double balance = _extractBalance(body);
    String reference = _extractReference(body);
    
    return MpesaTransaction(
      id: null,
      amount: amount,
      type: TransactionType.expense,
      mpesaType: MpesaTransactionType.withdrawal,
      description: 'Cash withdrawal from $agent',
      date: date,
      reference: reference,
      balance: balance,
      category: 'ATM/Cash',
    );
  }
  
  /// Parse payment messages
  static MpesaTransaction? _parsePayment(String body, DateTime date, SmsMessage smsMessage) {
    // Pattern: "confirmed. ksh1,200.00 paid to safaricom ltd on 15/12/21 at 5:10 pm"
    RegExp pattern = RegExp(
      r'ksh([\d,]+\.?\d*)\s+paid\s+to\s+(.+?)\s+on',
      caseSensitive: false
    );
    
    Match? match = pattern.firstMatch(body);
    if (match == null) return null;
    
    double amount = _parseAmount(match.group(1));
    String merchant = match.group(2)?.trim() ?? '';
    double balance = _extractBalance(body);
    String reference = _extractReference(body);
    
    return MpesaTransaction(
      id: null,
      amount: amount,
      type: TransactionType.expense,
      mpesaType: MpesaTransactionType.payment,
      description: 'Payment to $merchant',
      date: date,
      reference: reference,
      balance: balance,
      category: 'Bills/Payments',
    );
  }
  
  /// Parse paybill messages
  static MpesaTransaction? _parsePaybill(String body, DateTime date, SmsMessage smsMessage) {
    // Pattern: "confirmed. ksh800.00 paid to kenya power - kplc for account 1234567890 on 15/12/21"
    RegExp pattern = RegExp(
      r'ksh([\d,]+\.?\d*)\s+paid\s+to\s+(.+?)\s+for\s+account\s+(\w+)',
      caseSensitive: false
    );
    
    Match? match = pattern.firstMatch(body);
    if (match == null) return null;
    
    double amount = _parseAmount(match.group(1));
    String company = match.group(2)?.trim() ?? '';
    String account = match.group(3) ?? '';
    double balance = _extractBalance(body);
    String reference = _extractReference(body);
    
    return MpesaTransaction(
      id: null,
      amount: amount,
      type: TransactionType.expense,
      mpesaType: MpesaTransactionType.paybill,
      description: 'PayBill to $company (Acc: $account)',
      date: date,
      reference: reference,
      balance: balance,
      category: 'Bills/Payments',
    );
  }
  
  /// Parse buy goods messages
  static MpesaTransaction? _parseBuyGoods(String body, DateTime date, SmsMessage smsMessage) {
    // Variant 1: "ksh... paid for goods from [merchant] till no [till]"
    RegExp v1 = RegExp(
      r'ksh([\d,]+\.?\d*)\s+paid\s+for\s+goods\s+from\s+(.+?)\s+till\s+no\s+(\d+)',
      caseSensitive: false
    );
    // Variant 2: "ksh... paid to [merchant] till no [till]"
    RegExp v2 = RegExp(
      r'ksh([\d,]+\.?\d*)\s+paid\s+to\s+(.+?)\s+till\s+no\s+(\d+)',
      caseSensitive: false
    );
    // Variant 3: "ksh... paid to [merchant] [till]"
    RegExp v3 = RegExp(
      r'ksh([\d,]+\.?\d*)\s+paid\s+to\s+(.+?)\s+(\d{4,})',
      caseSensitive: false
    );
    // Variant 4: Generic buy-goods style without till number
    RegExp v4 = RegExp(
      r'ksh([\d,]+\.?\d*)\s+paid\s+(?:to|for)\s+(?:goods\s+from\s+)?(.+?)(?:\s+on|\.|$)',
      caseSensitive: false
    );

    Match? match = v1.firstMatch(body) ?? v2.firstMatch(body) ?? v3.firstMatch(body) ?? v4.firstMatch(body);
    if (match == null) return null;

    double amount = _parseAmount(match.group(1));
    String merchant = match.group(2)?.trim() ?? '';
    String tillNo = (match.groupCount >= 3 ? (match.group(3) ?? '') : '');
    double balance = _extractBalance(body);
    String reference = _extractReference(body);
    
    return MpesaTransaction(
      id: null,
      amount: amount,
      type: TransactionType.expense,
      mpesaType: MpesaTransactionType.buygoods,
      description: tillNo.isNotEmpty
          ? 'Buy Goods from $merchant (Till: $tillNo)'
          : 'Buy Goods from $merchant',
      date: date,
      reference: reference,
      balance: balance,
      category: 'Shopping',
    );
  }
  
  /// Parse airtime purchase messages
  static MpesaTransaction? _parseAirtimePurchase(String body, DateTime date, SmsMessage smsMessage) {
    // Pattern 1: "confirmed. you bought ksh50.00 of airtime for 0712345678 on 14/11/24"
    RegExp pattern1 = RegExp(
      r'bought\s+ksh([\d,]+\.?\d*)\s+of\s+airtime\s+for\s+(\d{10})',
      caseSensitive: false
    );
    
    // Pattern 2: "bought airtime for ksh50.00"
    RegExp pattern2 = RegExp(
      r'bought\s+airtime\s+for\s+ksh([\d,]+\.?\d*)',
      caseSensitive: false
    );
    
    // Pattern 3: General airtime pattern
    RegExp pattern3 = RegExp(
      r'airtime.*ksh([\d,]+\.?\d*)',
      caseSensitive: false
    );
    
    Match? match = pattern1.firstMatch(body);
    String recipientNumber = '';
    
    if (match != null) {
      recipientNumber = match.group(2) ?? '';
    } else {
      match = pattern2.firstMatch(body) ?? pattern3.firstMatch(body);
    }
    
    if (match == null) return null;
    
    double amount = _parseAmount(match.group(1));
    double balance = _extractBalance(body);
    String reference = _extractReference(body);
    
    String description = recipientNumber.isNotEmpty 
        ? 'Airtime purchase for $recipientNumber'
        : 'Airtime purchase';
    
    return MpesaTransaction(
      id: null,
      amount: amount,
      type: TransactionType.expense,
      mpesaType: MpesaTransactionType.airtimePurchase,
      description: description,
      date: date,
      reference: reference,
      balance: balance,
      category: 'Data & Airtime',
      subType: 'Airtime',
      recipientNumber: recipientNumber.isNotEmpty ? recipientNumber : null,
    );
  }
  
  /// Parse bundle purchase messages
  static MpesaTransaction? _parseBundlePurchase(String body, DateTime date, SmsMessage smsMessage) {
    // Pattern 1: "confirmed. ksh99.00 paid to safaricom bundles"
    RegExp pattern1 = RegExp(
      r'ksh([\d,]+\.?\d*)\s+paid\s+to\s+(.+?bundles?.*)(?:\s+on|\.|$)',
      caseSensitive: false
    );
    
    // Pattern 2: "you have successfully purchased [bundle_name] for ksh55.00"
    RegExp pattern2 = RegExp(
      r'purchased\s+(.+?)\s+for\s+ksh([\d,]+\.?\d*)',
      caseSensitive: false
    );
    
    // Pattern 3: "sent to data bundles for ksh..."
    RegExp pattern3 = RegExp(
      r'sent\s+to\s+(.+?bundles?.*)\s+for.*ksh([\d,]+\.?\d*)',
      caseSensitive: false
    );
    
    // Pattern 4: Generic bundle pattern
    RegExp pattern4 = RegExp(
      r'ksh([\d,]+\.?\d*).*(?:bundle|data)',
      caseSensitive: false
    );
    
    // Pattern 5: "Ksh... sent to ... bundles ... for account ... on ..."
    // Example: "Ksh20.00 sent to SAFARICOM DATA BUNDLES for account SAFARICOM DATA BUNDLES on 19/8/25..."
    RegExp pattern5 = RegExp(
      r'ksh([\d,]+\.?\d*)\s+sent\s+to\s+(.+?bundles?.*?)(?:\s+for\s+account\s+(.+?))?(?:\s+on|\.|$)',
      caseSensitive: false
    );
    
    Match? match = (pattern1.firstMatch(body) != null || pattern2.hasMatch(body))
        ? (pattern1.firstMatch(body) ?? pattern2.firstMatch(body))
        : (pattern3.firstMatch(body) ?? pattern5.firstMatch(body) ?? pattern4.firstMatch(body));
    
    if (match == null) return null;
    
    double amount = 0.0;
    String bundleType = '';
    
    if (pattern2.hasMatch(body)) {
      // Pattern 2: bundle name first, then amount
      bundleType = match.group(1)?.trim() ?? 'Data Bundle';
      amount = _parseAmount(match.group(2));
    } else if (pattern1.hasMatch(body) || pattern3.hasMatch(body)) {
      // Pattern 1 & 3: amount first, then bundle info
      amount = _parseAmount(match.group(1));
      bundleType = match.group(2)?.trim() ?? 'Data Bundle';
    } else if (pattern5.hasMatch(body)) {
      // Pattern 5: amount first, with explicit "sent to ... bundles ... for account ..."
      amount = _parseAmount(match.group(1));
      // Prefer the account name if present, else the bundles entity
      final String entity = (match.group(3)?.trim().isNotEmpty ?? false)
          ? (match.group(3)?.trim() ?? '')
          : (match.group(2)?.trim() ?? '');
      bundleType = entity.isNotEmpty ? entity : 'Data Bundle';
    } else {
      // Pattern 4: Generic
      amount = _parseAmount(match.group(1));
      bundleType = 'Data Bundle';
    }
    
    double balance = _extractBalance(body);
    String reference = _extractReference(body);
    
    // Clean up bundle type name
    bundleType = bundleType.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (bundleType.toLowerCase().contains('safaricom')) {
      bundleType = bundleType.replaceAll(RegExp(r'safaricom\s*', caseSensitive: false), '').trim();
    }
    
    String description = bundleType.isNotEmpty && bundleType != 'Data Bundle' 
        ? 'Data Bundle: $bundleType'
        : 'Data Bundle purchase';
    
    return MpesaTransaction(
      id: null,
      amount: amount,
      type: TransactionType.expense,
      mpesaType: MpesaTransactionType.bundlePurchase,
      description: description,
      date: date,
      reference: reference,
      balance: balance,
      category: 'Data & Airtime',
      subType: bundleType,
    );
  }
  
  /// Extract amount from string and parse to double
  static double _parseAmount(String? amountStr) {
    if (amountStr == null || amountStr.isEmpty) return 0.0;
    
    // Remove commas, spaces, and currency symbols
    String cleanAmount = amountStr
        .replaceAll(',', '')
        .replaceAll(' ', '')
        .replaceAll('ksh', '')
        .replaceAll('KSh', '')
        .replaceAll('KSH', '')
        .trim();
    
    // Try to parse the cleaned amount
    final parsed = double.tryParse(cleanAmount);
    
    // Validate the amount is reasonable (between 0.01 and 1,000,000)
    if (parsed != null && parsed > 0.0 && parsed <= 1000000.0) {
      return parsed;
    }
    
    print('Invalid amount parsed: $amountStr -> $cleanAmount -> $parsed');
    return 0.0;
  }
  
  /// Extract M-Pesa balance from message body
  static double _extractBalance(String body) {
    // Multiple patterns to catch different balance formats
    final List<RegExp> balancePatterns = [
      RegExp(r'm-pesa\s+balance\s+is\s+ksh\s*([\d,]+\.?\d*)', caseSensitive: false),
      RegExp(r'balance\s+is\s+ksh\s*([\d,]+\.?\d*)', caseSensitive: false),
      RegExp(r'account\s+balance\s+ksh\s*([\d,]+\.?\d*)', caseSensitive: false),
      RegExp(r'new\s+balance\s+is\s+ksh\s*([\d,]+\.?\d*)', caseSensitive: false),
    ];
    
    for (final pattern in balancePatterns) {
      final match = pattern.firstMatch(body);
      if (match != null) {
        final balance = _parseAmount(match.group(1));
        if (balance > 0.0) {
          return balance;
        }
      }
    }
    
    return 0.0;
  }
  
  /// Extract transaction reference from message body
  static String _extractReference(String body) {
    // Multiple patterns to catch different reference formats
    final List<RegExp> referencePatterns = [
      RegExp(r'transaction\s+(?:id|code|ref)[\s:]+([a-zA-Z0-9]+)', caseSensitive: false),
      RegExp(r'ref\.?\s*(?:no\.?\s*)?:?\s*([a-zA-Z0-9]{8,15})', caseSensitive: false),
      RegExp(r'code\s*:?\s*([a-zA-Z0-9]{8,15})', caseSensitive: false),
      RegExp(r'receipt\s*(?:no|number)?\.?\s*:?\s*([a-zA-Z0-9]{8,15})', caseSensitive: false),
      RegExp(r'\b([A-Z0-9]{8,15})\b\.?\s*$', caseSensitive: false), // End of message pattern
    ];
    
    for (final pattern in referencePatterns) {
      final match = pattern.firstMatch(body);
      if (match != null) {
        final reference = match.group(1)?.trim() ?? '';
        if (reference.isNotEmpty && reference.length >= 6) {
          return reference.toUpperCase();
        }
      }
    }
    
    // Generate a fallback reference based on message content hash
    if (body.isNotEmpty) {
      return 'REF${body.hashCode.abs().toString().substring(0, 8)}';
    }
    
    return '';
  }
  
  /// Get category suggestions based on transaction description
  static String suggestCategory(String description) {
    description = description.toLowerCase();
    
    if (description.contains('supermarket') || description.contains('shop') || description.contains('store')) {
      return 'Groceries';
    } else if (description.contains('fuel') || description.contains('petrol') || description.contains('gas')) {
      return 'Transport';
    } else if (description.contains('restaurant') || description.contains('hotel') || description.contains('food')) {
      return 'Food & Dining';
    } else if (description.contains('kplc') || description.contains('power') || description.contains('electricity')) {
      return 'Utilities';
    } else if (description.contains('water') || description.contains('nairobi water')) {
      return 'Utilities';
    } else if (description.contains('safaricom') || description.contains('airtel') || description.contains('telkom')) {
      return 'Communication';
    } else if (description.contains('airtime') || description.contains('data bundle') || description.contains('bundles')) {
      return 'Data & Airtime';
    } else if (description.contains('school') || description.contains('university') || description.contains('college')) {
      return 'Education';
    } else if (description.contains('hospital') || description.contains('clinic') || description.contains('doctor')) {
      return 'Healthcare';
    } else if (description.contains('fuliza') && description.contains('amount')) {
      return 'Fuliza/Loans';
    } else if (description.contains('fuliza') || description.contains('fee') || description.contains('charge')) {
      return 'Fees/Charges';
    }
    
    return 'Others';
  }
}