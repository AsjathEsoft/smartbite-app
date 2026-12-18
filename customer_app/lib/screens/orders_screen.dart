import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/customer_models.dart';
import '../providers/customer_data_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/customer_widgets.dart';
import 'order_detail_screen.dart';

class CustomerOrdersScreen extends StatelessWidget {
  const CustomerOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<CustomerDataProvider>();
    final orders = data.orders;

    return Column(
      children: [
        ConnectionStatusBanner(
          isOffline: data.isOffline || !data.isNetworkAvailable,
          isNetworkAvailable: data.isNetworkAvailable,
          hasPendingSync: data.hasPendingChanges,
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => data.loadOrders(),
            child: orders.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 100),
                      EmptyStateWidget(
                        icon: Icons.receipt_long_outlined,
                        title: 'No orders yet',
                        subtitle: 'Your placed orders and live status updates will appear here.',
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: orders.length,
                    itemBuilder: (context, index) {
                      final o = orders[index];
                      final orderId = (o['id'] ?? '').toString();
                      final ref = (o['order_reference'] ?? orderId).toString();
                      final status =
                          (o['order_status'] ?? o['status'] ?? 'PENDING')
                              .toString();
                      final payment = (o['payment_status'] ?? 'UNPAID')
                          .toString();
                      final totalCents =
                          (o['total_cents'] as num?)?.toInt() ?? 0;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(12),
                          title: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                ref,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                status.replaceAll('_', ' '),
                                style: const TextStyle(
                                  color: CustomerTheme.primaryOrange,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              '${LkrHelper.format(totalCents)} • Payment: $payment',
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    CustomerOrderDetailScreen(orderId: orderId),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}
