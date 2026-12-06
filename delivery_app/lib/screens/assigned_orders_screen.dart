import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/delivery_data_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/delivery_widgets.dart';
import 'assignment_detail_screen.dart';

class AssignedOrdersScreen extends StatelessWidget {
  const AssignedOrdersScreen({super.key});

  Future<void> _declineWithReason(BuildContext context, String assignmentId) async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Decline Assignment'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Reason (optional)'),
          maxLines: 2,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: DeliveryTheme.errorRed),
            onPressed: () async {
              Navigator.pop(ctx);
              final data = context.read<DeliveryDataProvider>();
              final ok = await data.performAction(
                assignmentId,
                'decline',
                body: {'reason': ctrl.text.trim()},
              );
              if (!context.mounted) return;
              if (!ok && data.error != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(data.error!), backgroundColor: DeliveryTheme.errorRed),
                );
              }
            },
            child: const Text('Decline'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DeliveryDataProvider>();
    final items = data.assignments;

    return RefreshIndicator(
      onRefresh: () => data.loadAssignments(),
      child: items.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 110),
                EmptyStateWidget(
                  icon: Icons.assignment_turned_in_outlined,
                  title: 'No assigned orders',
                  subtitle: 'New delivery assignments from SmartBite Admin will appear here.',
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return DeliveryOrderCard(
                  item: item,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AssignmentDetailScreen(assignmentId: item.id),
                      ),
                    );
                  },
                  onAccept: () async {
                    final ok = await data.performAction(item.id, 'accept');
                    if (!context.mounted) return;
                    if (!ok && data.error != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(data.error!), backgroundColor: DeliveryTheme.errorRed),
                      );
                    }
                  },
                  onDecline: () => _declineWithReason(context, item.id),
                );
              },
            ),
    );
  }
}
