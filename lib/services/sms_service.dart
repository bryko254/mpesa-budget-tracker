import 'package:permission_handler/permission_handler.dart';
import 'package:another_telephony/telephony.dart';

class SmsService {
  final Telephony _telephony = Telephony.instance;

  /// Request SMS permissions from user
  Future<bool> requestSmsPermissions() async {
    try {
      // Request multiple permissions at once
      Map<Permission, PermissionStatus> statuses = await [
        Permission.sms,
        Permission.phone,
      ].request();

      // Check if all permissions are granted
      return statuses.values.every((status) => status == PermissionStatus.granted);
    } catch (e) {
      print('Error requesting SMS permissions: $e');
      return false;
    }
  }

  /// Check if SMS permissions are already granted
  Future<bool> hasSmsPermissions() async {
    try {
      bool? smsPermission = await _telephony.requestSmsPermissions;
      return smsPermission ?? false;
    } catch (e) {
      print('Error checking SMS permissions: $e');
      return false;
    }
  }

  /// Get all SMS messages from M-Pesa
  Future<List<SmsMessage>> getMpesaMessages({int? limit}) async {
    try {
      if (!await hasSmsPermissions()) {
        throw Exception('SMS permissions not granted');
      }

      List<SmsMessage> messages = await _telephony.getInboxSms(
        columns: [SmsColumn.BODY, SmsColumn.DATE, SmsColumn.ADDRESS],
        filter: SmsFilter.where(SmsColumn.ADDRESS)
            .equals('MPESA')
            .or(SmsColumn.ADDRESS)
            .equals('M-PESA'),
        sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.DESC)],
      );

      // Apply limit if specified
      if (limit != null && messages.length > limit) {
        messages = messages.take(limit).toList();
      }

      return messages;
    } catch (e) {
      print('Error getting M-Pesa messages: $e');
      return [];
    }
  }

  /// Get recent M-Pesa messages (last 30 days)
  Future<List<SmsMessage>> getRecentMpesaMessages() async {
    try {
      if (!await hasSmsPermissions()) {
        throw Exception('SMS permissions not granted');
      }

      final thirtyDaysAgo = DateTime.now().subtract(Duration(days: 30));
      final timestamp = thirtyDaysAgo.millisecondsSinceEpoch;

      List<SmsMessage> messages = await _telephony.getInboxSms(
        columns: [SmsColumn.BODY, SmsColumn.DATE, SmsColumn.ADDRESS],
        filter: SmsFilter.where(SmsColumn.ADDRESS)
            .equals('MPESA')
            .or(SmsColumn.ADDRESS)
            .equals('M-PESA')
            .and(SmsColumn.DATE)
            .greaterThan(timestamp.toString()),
        sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.DESC)],
      );

      return messages;
    } catch (e) {
      print('Error getting recent M-Pesa messages: $e');
      return [];
    }
  }

  /// Listen for incoming SMS messages
  void listenForNewSms(Function(SmsMessage) onNewMessage) {
    _telephony.listenIncomingSms(
      onNewMessage: (SmsMessage message) {
        // Only process M-Pesa messages
        if (message.address == 'MPESA' || message.address == 'M-PESA') {
          onNewMessage(message);
        }
      },
      listenInBackground: true,
    );
  }

  /// Stop listening for SMS messages
  void stopListening() {
    // Note: telephony plugin doesn't provide explicit stop method
    // The listener will be automatically stopped when app is destroyed
  }
}