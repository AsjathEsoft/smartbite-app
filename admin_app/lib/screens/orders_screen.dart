import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/admin_models.dart';
import '../providers/admin_data_provider.dart';
import '../theme/app_theme.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String _selectedStatus = '';

  static const List<Map<String, String>> _filters = [
    {'label': 'All', 'value': ''},
    {'label': 'Pending', 'value': 'PENDING'},
    {'label': 'Accepted', 'value': 'ACCEPTED'},
    {'label': 'Preparing', 'value': 'PREPARING'},
    {'label': 'Ready', 'value': 'READY_FOR_PICKUP'},
    {'label': 'Out for Delivery', 'value': 'OUT_FOR_DELIVERY'},
    {'label': 'Delivered', 'value': 'DELIVERED'},
    {'label': 'Cancelled', 'value': 'CANCELLED'},
  ];

  Color _statusColor(String status) {
    switch (status) {
      case 'PENDING':
        return Colors.blue;
      case 'ACCEPTED':
      case 'PREPARING':
        return AdminTheme.primaryOrange;
      case 'READY_FOR_PICKUP':
      case 'OUT_FOR_DELIVERY':
        return AdminTheme.adminAccent;
      case 'DELIVERED':
        return AdminTheme.successGreen;
      case 'REJECTED':
      case 'CANCELLED':
        return AdminTheme.errorRed;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AdminDataProvider>();
    final orders = data.orders;

    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: _filters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final item = _filters[index];
              final selected = _selectedStatus == item['value'];
              return ChoiceChip(
                label: Text(item['label']!),
                selected: selected,
                onSelected: (_) {
                  setState(() => _selectedStatus = item['value']!);
                  context.read<AdminDataProvider>().loadOrders(status: item['value']);
                },
              );
            },
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => data.loadOrders(status: _selectedStatus),
            child: orders.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 120),
                      Center(child: Text('No orders found for this filter.')),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: orders.length,
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      final orderId = (order['id'] ?? '').toString();
                      final ref = (order['order_reference'] ?? orderId).toString();
                      final status = (order['order_status'] ?? 'PENDING').toString();
                      final customerName = (order['customer_name'] ?? 'Customer').toString();
                      final assignment = order['assignment'];
                      final driverName = assignment is Map
                          ? (assignment['delivery_person_name'] ?? '').toString()
                          : (order['delivery_person_name'] ?? '').toString();
                      final totalCents = (order['total_cents'] as num?)?.toInt() ?? 0;
                      final paymentStatus = (order['payment_status'] ?? 'UNPAID').toString();
                      final statusColor = _statusColor(status);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(12),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ref,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  status.replaceAll('_', ' '),
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Customer: $customerName'),
                                if (driverName.isNotEmpty) Text('Rider: $driverName'),
                                const SizedBox(height: 4),
                                Text(
                                  '${LkrHelper.format(totalCents)} • Payment: $paymentStatus',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => OrderDetailScreen(orderId: orderId),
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
