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
  unknown,
}

class MpesaParser {
  static final NumberFormat _currencyFormat = NumberFormat('#,##0.00');
  
  /// Parse M-Pesa SMS message and extract transaction data
  static MpesaTransaction? parseMessage(SmsMessage smsMessage) {
    try {
      String body = smsMessage.body?.toLowerCase() ?? '';
      DateTime date = DateTime.fromMillisecondsSinceEpoch(smsMessage.date ?? 0);
      
      if (body.isEmpty) return null;
      
      // Determine transaction type and parse accordingly
      if (body.contains('sent to') || body.contains('send money')) {
        return _parseSentMoney(body, date, smsMessage);
      } else if (body.contains('received') || body.contains('you have received')) {
        return _parseReceivedMoney(body, date, smsMessage);
      } else if (body.contains('withdraw') || body.contains('cash withdrawal')) {
        return _parseWithdrawal(body, date, smsMessage);
      } else if (body.contains('paid to') || body.contains('payment')) {
        return _parsePayment(body, date, smsMessage);
      } else if (body.contains('paybill') || body.contains('pay bill')) {
        return _parsePaybill(body, date, smsMessage);
      } else if (body.contains('buy goods') || body.contains('buygoods')) {
        return _parseBuyGoods(body, date, smsMessage);
      }
      
      return null;
    } catch (e) {
      print('Error parsing M-Pesa message: $e');
      return null;
    }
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
    // Pattern: "confirmed. ksh350.00 paid for goods from mama mboga ltd till no 12345 on 15/12/21"
    RegExp pattern = RegExp(
      r'ksh([\d,]+\.?\d*)\s+paid\s+for\s+goods\s+from\s+(.+?)\s+till\s+no\s+(\d+)',
      caseSensitive: false
    );
    
    Match? match = pattern.firstMatch(body);
    if (match == null) return null;
    
    double amount = _parseAmount(match.group(1));
    String merchant = match.group(2)?.trim() ?? '';
    String tillNo = match.group(3) ?? '';
    double balance = _extractBalance(body);
    String reference = _extractReference(body);
    
    return MpesaTransaction(
      id: null,
      amount: amount,
      type: TransactionType.expense,
      mpesaType: MpesaTransactionType.buygoods,
      description: 'Buy Goods from $merchant (Till: $tillNo)',
      date: date,
      reference: reference,
      balance: balance,
      category: 'Shopping',
    );
  }
  
  /// Extract amount from string and parse to double
  static double _parseAmount(String? amountStr) {
    if (amountStr == null) return 0.0;
    String cleanAmount = amountStr.replaceAll(',', '').replaceAll(' ', '');
    return double.tryParse(cleanAmount) ?? 0.0;
  }
  
  /// Extract M-Pesa balance from message body
  static double _extractBalance(String body) {
    RegExp balancePattern = RegExp(
      r'm-pesa\s+balance\s+is\s+ksh([\d,]+\.?\d*)',
      caseSensitive: false
    );
    
    Match? match = balancePattern.firstMatch(body);
    if (match != null) {
      return _parseAmount(match.group(1));
    }
    return 0.0;
  }
  
  /// Extract transaction reference from message body
  static String _extractReference(String body) {
    // Pattern: transaction id or reference code (usually alphanumeric)
    RegExp refPattern = RegExp(
      r'transaction\s+(?:id|code|ref)[\s:]+([a-zA-Z0-9]+)',
      caseSensitive: false
    );
    
    Match? match = refPattern.firstMatch(body);
    if (match != null) {
      return match.group(1) ?? '';
    }
    
    // Alternative pattern for reference at end of message
    RegExp altRefPattern = RegExp(
      r'\b([A-Z0-9]{8,12})\b',
      caseSensitive: false
    );
    
    match = altRefPattern.firstMatch(body);
    return match?.group(1) ?? '';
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
    } else if (description.contains('school') || description.contains('university') || description.contains('college')) {
      return 'Education';
    } else if (description.contains('hospital') || description.contains('clinic') || description.contains('doctor')) {
      return 'Healthcare';
    }
    
    return 'Others';
  }
}