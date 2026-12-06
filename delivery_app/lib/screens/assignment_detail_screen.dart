import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/delivery_models.dart';
import '../providers/delivery_data_provider.dart';
import '../theme/app_theme.dart';

class AssignmentDetailScreen extends StatefulWidget {
  const AssignmentDetailScreen({super.key, required this.assignmentId});

  final String assignmentId;

  @override
  State<AssignmentDetailScreen> createState() => _AssignmentDetailScreenState();
}

class _AssignmentDetailScreenState extends State<AssignmentDetailScreen> {
  Map<String, dynamic>? _detail;
  bool _loading = true;
  bool _acting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await context.read<DeliveryDataProvider>().getAssignmentDetail(widget.assignmentId);
    if (!mounted) return;
    setState(() {
      _detail = res;
      _loading = false;
    });
  }

  Future<void> _runAction(String action, {Map<String, dynamic>? body, String? successMsg}) async {
    setState(() => _acting = true);
    final data = context.read<DeliveryDataProvider>();
    final ok = await data.performAction(widget.assignmentId, action, body: body);
    if (!mounted) return;
    setState(() => _acting = false);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(successMsg ?? 'Delivery status updated.'),
          backgroundColor: DeliveryTheme.primaryGreen,
        ),
      );
      await _load();
    } else if (data.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(data.error!), backgroundColor: DeliveryTheme.errorRed),
      );
    }
  }

  Future<void> _confirmCompleteWithCash(int totalCents, bool alreadyPaid) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Delivery & Cash'),
        content: Text(
          alreadyPaid
              ? 'Mark this order as DELIVERED?'
              : 'Confirm you collected ${LkrHelper.format(totalCents)} in cash and delivered the order?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: DeliveryTheme.primaryGreen),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm Delivered'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _runAction(
        'complete',
        body: {'confirm_cash_collected': !alreadyPaid},
        successMsg: 'Order delivered & cash settled!',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _detail;
    return Scaffold(
      appBar: AppBar(title: Text(d?['order_reference']?.toString() ?? 'Delivery Detail')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : d == null
              ? const Center(child: Text('Could not load assignment details.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildInfoCard(d),
                      const SizedBox(height: 12),
                      _buildItemsCard(d),
                      if (d['delivery_feedback'] is Map) ...[
                        const SizedBox(height: 12),
                        _buildFeedbackCard(
                          (d['delivery_feedback'] as Map).cast<String, dynamic>(),
                        ),
                      ],
                      const SizedBox(height: 12),
                      _buildActionButtons(d),
                    ],
                  ),
                ),
    );
  }

  Widget _buildInfoCard(Map<String, dynamic> d) {
    final total = (d['total_cents'] as num?)?.toInt() ?? 0;
    final payStatus = (d['payment_status'] ?? 'UNPAID').toString();
    final instructions = (d['customer_instructions'] ?? '').toString();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Assignment: ${d['assignment_status']} • Order: ${d['order_status']}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const Divider(height: 18),
            const Text('Pickup: SmartBite Central Kitchen, Colombo'),
            const SizedBox(height: 6),
            if (d['customer_name'] != null) Text('Customer: ${d['customer_name']}'),
            if (d['customer_phone'] != null) Text('Phone: ${d['customer_phone']}'),
            Text('Address: ${d['delivery_address_snapshot'] ?? ''}'),
            if (instructions.isNotEmpty) Text('Instructions: $instructions'),
            const Divider(height: 18),
            Text(
              'Cash on Delivery: ${LkrHelper.format(total)} ($payStatus)',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: payStatus == 'PAID' ? DeliveryTheme.primaryGreen : DeliveryTheme.primaryOrange,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemsCard(Map<String, dynamic> d) {
    final items = (d['items'] as List?) ?? const [];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Order Items', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 8),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text('${item['quantity']}x ${item['product_name'] ?? ''}')),
                    Text(LkrHelper.format((item['line_total_cents'] as num?)?.toInt() ?? 0)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedbackCard(Map<String, dynamic> fb) {
    final rating = (fb['delivery_rating'] as num?)?.toInt() ?? 0;
    final comment = (fb['delivery_comment'] ?? '').toString().trim();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Customer Delivery Feedback',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (int i = 1; i <= 5; i++)
                  Icon(
                    i <= rating ? Icons.star_rounded : Icons.star_border_rounded,
                    size: 20,
                    color: DeliveryTheme.primaryOrange,
                  ),
                const SizedBox(width: 6),
                Text(
                  '$rating/5',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            if (comment.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(comment),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons(Map<String, dynamic> d) {
    final assignStatus = (d['assignment_status'] ?? '').toString();
    final orderStatus = (d['order_status'] ?? '').toString();
    final payStatus = (d['payment_status'] ?? 'UNPAID').toString();
    final total = (d['total_cents'] as num?)?.toInt() ?? 0;

    if (assignStatus == 'ASSIGNED') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: DeliveryTheme.primaryGreen,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _acting ? null : () => _runAction('accept', successMsg: 'Assignment accepted!'),
            icon: const Icon(Icons.check),
            label: const Text('Accept Assignment', style: TextStyle(fontSize: 16)),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _acting ? null : () => _runAction('decline', successMsg: 'Assignment declined.'),
            icon: const Icon(Icons.close, color: DeliveryTheme.errorRed),
            label: const Text('Decline Assignment', style: TextStyle(color: DeliveryTheme.errorRed)),
          ),
        ],
      );
    }

    if (assignStatus == 'ACCEPTED') {
      final ready = orderStatus == 'READY_FOR_PICKUP';
      return FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: DeliveryTheme.primaryGreen,
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
        onPressed: (_acting || !ready)
            ? null
            : () => _runAction('pickup', successMsg: 'Food pickup confirmed!'),
        icon: const Icon(Icons.inventory_2_outlined),
        label: Text(
          ready ? 'Confirm Food Pickup' : 'Waiting for Kitchen ($orderStatus)',
          style: const TextStyle(fontSize: 16),
        ),
      );
    }

    if (assignStatus == 'PICKED_UP' && orderStatus == 'PICKED_UP') {
      return FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: DeliveryTheme.primaryGreen,
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
        onPressed: _acting
            ? null
            : () => _runAction('out-for-delivery', successMsg: 'Marked Out for Delivery!'),
        icon: const Icon(Icons.delivery_dining),
        label: const Text('Start Delivery (Out for Delivery)', style: TextStyle(fontSize: 16)),
      );
    }

    if (assignStatus == 'PICKED_UP' && orderStatus == 'OUT_FOR_DELIVERY') {
      final paid = payStatus == 'PAID';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!paid)
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _acting
                  ? null
                  : () => _runAction('collect-cash', successMsg: 'Cash payment recorded!'),
              icon: const Icon(Icons.payments_outlined),
              label: Text('Confirm Cash Collected (${LkrHelper.format(total)})'),
            ),
          if (!paid) const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: DeliveryTheme.primaryGreen,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _acting ? null : () => _confirmCompleteWithCash(total, paid),
            icon: const Icon(Icons.done_all),
            label: Text(
              paid ? 'Confirm Delivery Completed' : 'Collect Cash & Complete Delivery',
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ],
      );
    }

    return const SizedBox.shrink();
  }
}
