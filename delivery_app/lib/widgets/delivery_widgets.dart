import 'package:flutter/material.dart';

import '../models/delivery_models.dart';
import '../theme/app_theme.dart';

class ConnectionStatusBanner extends StatelessWidget {
  const ConnectionStatusBanner({
    super.key,
    required this.isOffline,
    this.isNetworkAvailable = true,
  });

  final bool isOffline;
  final bool isNetworkAvailable;

  @override
  Widget build(BuildContext context) {
    if (!isOffline) return const SizedBox.shrink();
    final statusText = isNetworkAvailable
        ? 'Delivery service is unavailable. Saved assignments are shown.'
        : 'You’re offline. Saved assignments are shown.';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isOffline ? const Color(0xFFFEECEB) : DeliveryTheme.lightGreen,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            isOffline ? Icons.cloud_off_rounded : Icons.cloud_outlined,
            size: 18,
            color: isOffline ? DeliveryTheme.errorRed : DeliveryTheme.darkGreen,
          ),
          const SizedBox(width: 8),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isOffline
                  ? DeliveryTheme.errorRed
                  : DeliveryTheme.primaryGreen,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              statusText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isOffline
                    ? DeliveryTheme.errorRed
                    : DeliveryTheme.darkGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DashboardSummaryCard extends StatelessWidget {
  const DashboardSummaryCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.accent = DeliveryTheme.primaryGreen,
    this.iconBg = DeliveryTheme.lightGreen,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accent;
  final Color iconBg;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accent, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: DeliveryTheme.secondaryText,
                      height: 1.2,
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

class EmptyStateWidget extends StatelessWidget {
  const EmptyStateWidget({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: DeliveryTheme.lightGreen,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, size: 32, color: DeliveryTheme.primaryGreen),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: DeliveryTheme.charcoal,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: DeliveryTheme.secondaryText,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class DeliveryOrderCard extends StatelessWidget {
  const DeliveryOrderCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onAccept,
    this.onDecline,
  });

  final DeliveryAssignmentModel item;
  final VoidCallback onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      item.orderReference,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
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
                      child: Text(
                        item.assignmentStatus,
                        style: const TextStyle(
                          color: DeliveryTheme.darkGreen,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Kitchen Status: ${item.orderStatus.replaceAll('_', ' ')}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: DeliveryTheme.charcoal,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Pickup: SmartBite Central Kitchen, Colombo',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: DeliveryTheme.secondaryText,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Deliver to: ${item.deliveryArea}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: DeliveryTheme.secondaryText,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Cash to Collect: ${item.paymentStatus == 'PAID' ? 'PAID' : LkrHelper.format(item.totalCents)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: DeliveryTheme.primaryOrange,
                    fontSize: 14,
                  ),
                ),
                if (item.assignmentStatus == 'ASSIGNED' &&
                    onAccept != null &&
                    onDecline != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: onDecline,
                          child: const Text(
                            'Decline',
                            style: TextStyle(
                              color: DeliveryTheme.errorRed,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: onAccept,
                          child: const Text(
                            'Accept',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
