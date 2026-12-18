import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/admin_models.dart';
import '../providers/admin_data_provider.dart';
import '../theme/app_theme.dart';
import 'order_detail_screen.dart';
import 'reviews_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AdminDataProvider>();
    final d = data.dashboard;
    final r = data.reports;

    if (data.isLoading && d.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final totalRev =
        (r['total_collected_revenue_cents'] ??
                d['total_collected_revenue_cents'] ??
                0)
            as num;
    final dailyRev = (r['daily_collected_revenue_cents'] ?? 0) as num;
    final monthlyRev = (r['monthly_collected_revenue_cents'] ?? 0) as num;
    final driverSummary = (r['delivery_person_summary'] as List?) ?? const [];

    return RefreshIndicator(
      onRefresh: data.loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (data.isOffline)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AdminTheme.softPeach,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                data.isNetworkAvailable
                    ? 'Service temporarily unavailable. Showing saved information.'
                    : 'You’re offline. Showing saved information.',
                style: const TextStyle(color: AdminTheme.adminAccent),
              ),
            ),
          if (data.error != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AdminTheme.errorRed.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                data.error!,
                style: const TextStyle(color: AdminTheme.errorRed),
              ),
            ),
          _RevenueSummaryCard(
            totalCents: totalRev.toInt(),
            dailyCents: dailyRev.toInt(),
            monthlyCents: monthlyRev.toInt(),
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.52,
            children: [
              _AdminStatCard(
                title: 'Total Orders',
                value: '${r['total_orders'] ?? d['total_orders'] ?? 0}',
                subtitle:
                    'Paid: ${r['paid_orders'] ?? 0} • Unpaid: ${r['unpaid_orders'] ?? 0}',
                icon: Icons.assignment_outlined,
                iconBg: const Color(0xFFEEF4FF),
                iconColor: AdminTheme.adminAccent,
              ),
              _AdminStatCard(
                title: 'Pending Orders',
                value: '${r['pending_orders'] ?? d['pending_orders'] ?? 0}',
                subtitle: 'Accepted: ${r['accepted_orders'] ?? 0}',
                icon: Icons.hourglass_bottom_rounded,
                iconBg: AdminTheme.softPeach,
                iconColor: AdminTheme.primaryOrange,
              ),
              _AdminStatCard(
                title: 'Active Deliveries',
                value:
                    '${r['active_deliveries'] ?? d['active_deliveries'] ?? 0}',
                subtitle:
                    'Completed: ${r['completed_orders'] ?? d['completed_orders'] ?? 0}',
                icon: Icons.delivery_dining_outlined,
                iconBg: const Color(0xFFF3EEFF),
                iconColor: AdminTheme.indigoAccent,
              ),
              _AdminStatCard(
                title: 'Cancelled / Rejected',
                value:
                    '${((r['cancelled_orders'] ?? 0) as num).toInt() + ((r['rejected_orders'] ?? 0) as num).toInt()}',
                subtitle:
                    'Canc: ${r['cancelled_orders'] ?? 0} • Rej: ${r['rejected_orders'] ?? 0}',
                icon: Icons.cancel_outlined,
                iconBg: const Color(0xFFFEECEB),
                iconColor: AdminTheme.errorRed,
              ),
              _AdminStatCard(
                title: 'Products',
                value: '${d['total_products'] ?? 0}',
                subtitle: '${d['available_products'] ?? 0} available',
                icon: Icons.room_service_outlined,
                iconBg: const Color(0xFFFFF5E8),
                iconColor: AdminTheme.primaryOrange,
              ),
              _AdminStatCard(
                title: 'Customers & Riders',
                value:
                    '${d['total_customers'] ?? 0} / ${d['total_delivery_persons'] ?? 0}',
                subtitle:
                    '${d['available_delivery_persons'] ?? 0} riders available',
                icon: Icons.people_outline,
                iconBg: AdminTheme.softGreen,
                iconColor: AdminTheme.successGreen,
              ),
            ],
          ),
          const SizedBox(height: 22),
          const _SectionHeading(title: 'Delivery Rider Performance'),
          const SizedBox(height: 10),
          if (driverSummary.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'No delivery rider statistics available yet.',
                  style: TextStyle(color: AdminTheme.secondaryText),
                ),
              ),
            )
          else
            for (final drv in driverSummary)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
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
                            color: AdminTheme.softPeach,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.delivery_dining_rounded,
                            color: AdminTheme.primaryOrange,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${drv['full_name'] ?? ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: AdminTheme.charcoal,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Completed: ${drv['completed_deliveries'] ?? 0} • Declined: ${drv['declined_deliveries'] ?? 0}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AdminTheme.secondaryText,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Builder(
                                builder: (_) {
                                  final count =
                                      (drv['delivery_review_count'] as num?)
                                          ?.toInt() ??
                                      0;
                                  final avg =
                                      drv['average_delivery_rating'] as num?;
                                  if (count > 0 && avg != null) {
                                    return Row(
                                      children: [
                                        const Icon(
                                          Icons.star_rounded,
                                          size: 14,
                                          color: AdminTheme.primaryOrange,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          '${avg.toStringAsFixed(1)} ($count ${count == 1 ? 'review' : 'reviews'})',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AdminTheme.primaryOrange,
                                          ),
                                        ),
                                      ],
                                    );
                                  }
                                  return const Text(
                                    'No ratings yet',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AdminTheme.secondaryText,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AdminTheme.softGreen,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            LkrHelper.format(
                              ((drv['cash_collected_cents'] ?? 0) as num)
                                  .toInt(),
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: AdminTheme.successGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(child: _SectionHeading(title: 'Customer Reviews')),
              TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ReviewsScreen()),
                ),
                icon: const Icon(Icons.rate_review_outlined, size: 16),
                label: const Text('View All'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (data.reviews.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'No customer reviews submitted yet.',
                  style: TextStyle(color: AdminTheme.secondaryText),
                ),
              ),
            )
          else
            for (final rev in data.reviews.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    onTap: () {
                      final oid = (rev['order_id'] ?? '').toString();
                      if (oid.isNotEmpty) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => OrderDetailScreen(orderId: oid),
                          ),
                        );
                      }
                    },
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AdminTheme.softPeach,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${rev['rating'] ?? 5}★',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AdminTheme.primaryOrange,
                        ),
                      ),
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${rev['order_reference'] ?? ''} • ${rev['customer_name'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        if (rev['delivery_rating'] != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AdminTheme.softGreen,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Rider ${rev['delivery_rating']}★',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AdminTheme.successGreen,
                              ),
                            ),
                          ),
                      ],
                    ),
                    subtitle: Text(
                      (rev['comment'] ?? '').toString().isEmpty
                          ? 'Rated by customer'
                          : '${rev['comment']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AdminTheme.secondaryText,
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

class _RevenueSummaryCard extends StatelessWidget {
  const _RevenueSummaryCard({
    required this.totalCents,
    required this.dailyCents,
    required this.monthlyCents,
  });

  final int totalCents;
  final int dailyCents;
  final int monthlyCents;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AdminTheme.adminAccent,
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -12,
            top: 8,
            child: Opacity(
              opacity: 0.12,
              child: Image.asset(
                'assets/branding/smartbite_symbol_white.png',
                width: 112,
                height: 112,
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 78,
              height: 10,
              decoration: const BoxDecoration(
                color: AdminTheme.primaryOrange,
                borderRadius: BorderRadius.only(topLeft: Radius.circular(12)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AdminTheme.cream,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.payments_rounded,
                        color: AdminTheme.primaryOrange,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Collected Revenue (Paid)',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            LkrHelper.format(totalCents),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 14,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Today: ${LkrHelper.format(dailyCents)}   |   This Month: ${LkrHelper.format(monthlyCents)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminStatCard extends StatelessWidget {
  const _AdminStatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AdminTheme.charcoal,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AdminTheme.adminAccent,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AdminTheme.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: AdminTheme.primaryOrange,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AdminTheme.adminAccent,
          ),
        ),
      ],
    );
  }
}
