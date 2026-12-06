import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/delivery_models.dart';
import '../providers/delivery_data_provider.dart';
import '../widgets/delivery_widgets.dart';
import 'assignment_detail_screen.dart';

class ActiveDeliveryScreen extends StatelessWidget {
  const ActiveDeliveryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DeliveryDataProvider>();
    final active = data.activeDeliveries;

    return RefreshIndicator(
      onRefresh: () => data.loadAssignments(),
      child: active.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 110),
                EmptyStateWidget(
                  icon: Icons.delivery_dining_outlined,
                  title: 'No active delivery',
                  subtitle: 'Accept an assigned order to start pickup and delivery.',
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: active.length,
              itemBuilder: (context, index) {
                final a = active[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(14),
                    title: Text(
                      '${a.orderReference} • ${a.orderStatus.replaceAll('_', ' ')}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Customer: ${a.customerName} (${a.customerPhone})\n'
                        'Address: ${a.deliveryArea}\n'
                        'COD: ${a.paymentStatus == 'PAID' ? 'PAID' : LkrHelper.format(a.totalCents)}',
                      ),
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AssignmentDetailScreen(assignmentId: a.id),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}
