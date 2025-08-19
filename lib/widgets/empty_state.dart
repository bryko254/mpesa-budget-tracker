import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;
  final Color? iconColor;
  final double iconSize;
  final EdgeInsetsGeometry? padding;

  const EmptyState({
    Key? key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
    this.iconColor,
    this.iconSize = 64,
    this.padding,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: iconSize,
            color: iconColor ?? Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
          ),
          SizedBox(height: AppSpacing.md),
          Text(
            title,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: AppSpacing.sm),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
            textAlign: TextAlign.center,
          ),
          if (action != null) ...[
            SizedBox(height: AppSpacing.lg),
            action!,
          ],
        ],
      ),
    );
  }
}

// Pre-defined empty states for common scenarios
class NoBudgetsEmptyState extends StatelessWidget {
  final VoidCallback? onCreateBudget;

  const NoBudgetsEmptyState({
    Key? key,
    this.onCreateBudget,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.account_balance_wallet_outlined,
      title: 'No budgets created yet',
      subtitle: 'Create your first budget to start tracking your spending and stay on top of your finances',
      iconColor: AppTheme.mpesaGreen,
      action: onCreateBudget != null
          ? ElevatedButton.icon(
              onPressed: onCreateBudget,
              icon: Icon(Icons.add),
              label: Text('Create Budget'),
            )
          : null,
    );
  }
}

class NoTransactionsEmptyState extends StatelessWidget {
  final VoidCallback? onSyncSms;

  const NoTransactionsEmptyState({
    Key? key,
    this.onSyncSms,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.receipt_long_outlined,
      title: 'No transactions found',
      subtitle: 'Sync your SMS messages to automatically import M-Pesa transactions, or check your filter settings',
      iconColor: AppTheme.mpesaAccent,
      action: onSyncSms != null
          ? ElevatedButton.icon(
              onPressed: onSyncSms,
              icon: Icon(Icons.sync),
              label: Text('Sync SMS'),
            )
          : null,
    );
  }
}

class NoDataEmptyState extends StatelessWidget {
  final VoidCallback? onRefresh;

  const NoDataEmptyState({
    Key? key,
    this.onRefresh,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.analytics_outlined,
      title: 'No data available',
      subtitle: 'There\'s no data to show yet. Try making some transactions or adjusting your date range',
      iconColor: AppTheme.infoColor,
      action: onRefresh != null
          ? TextButton.icon(
              onPressed: onRefresh,
              icon: Icon(Icons.refresh),
              label: Text('Refresh'),
            )
          : null,
    );
  }
}

class SearchEmptyState extends StatelessWidget {
  final String searchQuery;
  final VoidCallback? onClearSearch;

  const SearchEmptyState({
    Key? key,
    required this.searchQuery,
    this.onClearSearch,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.search_off_outlined,
      title: 'No results found',
      subtitle: 'No transactions match "$searchQuery". Try different search terms or clear your filters',
      iconColor: AppTheme.warningColor,
      action: onClearSearch != null
          ? TextButton(
              onPressed: onClearSearch,
              child: Text('Clear Search'),
            )
          : null,
    );
  }
}

class PermissionEmptyState extends StatelessWidget {
  final VoidCallback? onGrantPermission;

  const PermissionEmptyState({
    Key? key,
    this.onGrantPermission,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.sms_outlined,
      title: 'SMS Permission Required',
      subtitle: 'Grant SMS permission to automatically sync your M-Pesa transactions from messages',
      iconColor: AppTheme.warningColor,
      action: onGrantPermission != null
          ? ElevatedButton.icon(
              onPressed: onGrantPermission,
              icon: Icon(Icons.security),
              label: Text('Grant Permission'),
            )
          : null,
    );
  }
}