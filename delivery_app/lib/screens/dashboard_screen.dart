import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/delivery_models.dart';
import '../providers/delivery_auth_provider.dart';
import '../providers/delivery_data_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/delivery_widgets.dart';
import 'assignment_detail_screen.dart';
import 'delivery_feedback_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  String _initialsFor(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'SB';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<DeliveryAuthProvider>();
    final data = context.watch<DeliveryDataProvider>();
    final dash = data.dashboard;

    final driverName =
        (dash['driver_name'] ?? auth.user?['full_name'] ?? 'Rider').toString();
    final isAvailable = dash['is_available'] == true;
    final pending = (dash['pending_assignments'] as num?)?.toInt() ?? 0;
    final active = (dash['active_deliveries'] as num?)?.toInt() ?? 0;
    final completed = (dash['completed_deliveries'] as num?)?.toInt() ?? 0;
    final todayCompleted =
        (dash['todays_completed_deliveries'] as num?)?.toInt() ?? 0;
    final cashToday =
        (dash['cash_collected_today_cents'] as num?)?.toInt() ?? 0;
    final cashTotal =
        (dash['total_cash_collected_cents'] as num?)?.toInt() ?? 0;
    final avgDeliveryRating = dash['average_delivery_rating'] as num?;
    final deliveryReviewCount =
        (dash['delivery_review_count'] as num?)?.toInt() ?? 0;
    final nextTask = data.assignments.isNotEmpty
        ? data.assignments.first
        : null;

    return RefreshIndicator(
      onRefresh: () => data.loadAll(),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ConnectionStatusBanner(
            isOffline: data.isOffline || !data.isNetworkAvailable,
            isNetworkAvailable: data.isNetworkAvailable,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: DeliveryTheme.lightGreen,
                      child: Text(
                        _initialsFor(driverName),
                        style: const TextStyle(
                          color: DeliveryTheme.darkGreen,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            driverName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: DeliveryTheme.charcoal,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isAvailable
                                ? 'Available for new assignments'
                                : 'Unavailable / Off Duty',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isAvailable
                                  ? DeliveryTheme.secondaryText
                                  : DeliveryTheme.errorRed,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      height: 36,
                      width: 1,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: DeliveryTheme.border,
                    ),
                    Column(
                      children: [
                        const Text(
                          'Availability',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: DeliveryTheme.secondaryText,
                          ),
                        ),
                        Switch(
                          value: isAvailable,
                          activeTrackColor: DeliveryTheme.primaryGreen,
                          activeThumbColor: Colors.white,
                          onChanged: (val) async {
                            final ok = await data.toggleAvailability(val);
                            if (!context.mounted) return;
                            if (!ok && data.error != null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(data.error!),
                                  backgroundColor: DeliveryTheme.errorRed,
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 2.05,
              children: [
                DashboardSummaryCard(
                  title: 'Pending Assignments',
                  value: '$pending',
                  icon: Icons.notifications_active_outlined,
                  accent: DeliveryTheme.primaryOrange,
                  iconBg: DeliveryTheme.softPeach,
                ),
                DashboardSummaryCard(
                  title: 'Active Deliveries',
                  value: '$active',
                  icon: Icons.delivery_dining_outlined,
                  accent: DeliveryTheme.darkGreen,
                  iconBg: DeliveryTheme.lightGreen,
                ),
                DashboardSummaryCard(
                  title: "Today's Completed",
                  value: '$todayCompleted',
                  icon: Icons.calendar_today_outlined,
                  accent: DeliveryTheme.darkGreen,
                  iconBg: DeliveryTheme.lightGreen,
                ),
                DashboardSummaryCard(
                  title: 'Total Completed',
                  value: '$completed',
                  icon: Icons.check_circle_outline_rounded,
                  accent: DeliveryTheme.darkGreen,
                  iconBg: DeliveryTheme.lightGreen,
                ),
                DashboardSummaryCard(
                  title: 'Cash Collected Today',
                  value: LkrHelper.format(cashToday),
                  icon: Icons.payments_outlined,
                  accent: DeliveryTheme.darkGreen,
                  iconBg: DeliveryTheme.lightGreen,
                ),
                DashboardSummaryCard(
                  title: 'Total Cash Collected',
                  value: LkrHelper.format(cashTotal),
                  icon: Icons.account_balance_wallet_outlined,
                  accent: DeliveryTheme.darkGreen,
                  iconBg: DeliveryTheme.lightGreen,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const DeliveryFeedbackScreen(),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: DeliveryTheme.softPeach,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.star_rounded,
                          color: DeliveryTheme.primaryOrange,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Customer Feedback',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: DeliveryTheme.charcoal,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              deliveryReviewCount > 0 &&
                                      avgDeliveryRating != null
                                  ? '${avgDeliveryRating.toStringAsFixed(1)} ★ average • $deliveryReviewCount delivery ${deliveryReviewCount == 1 ? 'review' : 'reviews'}'
                                  : 'No ratings yet • View delivery reviews',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: DeliveryTheme.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: DeliveryTheme.darkGreen,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Next Pickup',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: DeliveryTheme.charcoal,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: DeliveryTheme.lightGreen,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Next Task',
                    style: TextStyle(
                      color: DeliveryTheme.darkGreen,
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: nextTask == null
                ? Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: DeliveryTheme.border),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.inbox_outlined,
                          color: DeliveryTheme.secondaryText,
                          size: 24,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'No assigned deliveries at the moment.',
                            style: TextStyle(
                              color: DeliveryTheme.secondaryText,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Material(
                    color: DeliveryTheme.lightGreen.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => AssignmentDetailScreen(
                              assignmentId: nextTask.id,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: DeliveryTheme.primaryGreen.withValues(
                              alpha: 0.25,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: DeliveryTheme.lightGreen,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.shopping_bag_rounded,
                                color: DeliveryTheme.darkGreen,
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Order ${nextTask.orderReference}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      color: DeliveryTheme.charcoal,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  const Text(
                                    'SmartBite Central Kitchen, Colombo',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: DeliveryTheme.secondaryText,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Status: ${nextTask.assignmentStatus} • ${nextTask.orderStatus.replaceAll('_', ' ')}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: DeliveryTheme.darkGreen,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: DeliveryTheme.darkGreen,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
