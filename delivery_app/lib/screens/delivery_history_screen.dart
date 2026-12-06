import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/delivery_models.dart';
import '../providers/delivery_data_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/delivery_widgets.dart';

class DeliveryHistoryScreen extends StatefulWidget {
  const DeliveryHistoryScreen({super.key});

  @override
  State<DeliveryHistoryScreen> createState() => _DeliveryHistoryScreenState();
}

class _DeliveryHistoryScreenState extends State<DeliveryHistoryScreen> {
  String _filter = 'all';

  static const List<Map<String, String>> _filters = [
    {'label': 'All', 'value': 'all'},
    {'label': 'Today', 'value': 'today'},
    {'label': 'Completed', 'value': 'completed'},
    {'label': 'Declined', 'value': 'declined'},
    {'label': 'Cancelled', 'value': 'cancelled'},
  ];

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DeliveryDataProvider>();
    final items = data.history;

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
              final f = _filters[index];
              return ChoiceChip(
                label: Text(f['label']!),
                selected: _filter == f['value'],
                onSelected: (_) {
                  setState(() => _filter = f['value']!);
                  context.read<DeliveryDataProvider>().loadHistory(filter: _filter);
                },
              );
            },
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => data.loadHistory(filter: _filter),
            child: items.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 100),
                      EmptyStateWidget(
                        icon: Icons.history,
                        title: 'No delivery history yet',
                        subtitle: 'Completed or declined deliveries will appear here.',
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final h = items[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: Icon(
                            h.assignmentStatus == 'COMPLETED'
                                ? Icons.check_circle
                                : Icons.cancel_outlined,
                            color: h.assignmentStatus == 'COMPLETED'
                                ? DeliveryTheme.primaryGreen
                                : DeliveryTheme.errorRed,
                          ),
                          title: Text(
                            '${h.orderReference} • ${h.assignmentStatus}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'Area: ${h.deliveryArea}\n'
                            'Amount: ${LkrHelper.format(h.totalCents)} (${h.paymentStatus})',
                          ),
                          isThreeLine: true,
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
