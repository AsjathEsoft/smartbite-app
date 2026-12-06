import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/admin_models.dart';
import '../providers/admin_data_provider.dart';
import '../theme/app_theme.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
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
    final res = await context.read<AdminDataProvider>().getOrderDetail(widget.orderId);
    if (!mounted) return;
    setState(() {
      _detail = res;
      _loading = false;
    });
  }

  Future<void> _performAction(String action, {Map<String, dynamic>? body}) async {
    setState(() => _acting = true);
    final provider = context.read<AdminDataProvider>();
    final ok = await provider.orderAction(widget.orderId, action, body: body);
    if (!mounted) return;
    setState(() => _acting = false);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order updated ($action).')),
      );
      await _load();
    } else if (provider.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(provider.error!), backgroundColor: AdminTheme.errorRed),
      );
    }
  }

  Future<void> _showAssignDriverDialog() async {
    final drivers = context.read<AdminDataProvider>().drivers;
    final activeDrivers = drivers.where((d) => d.isActive).toList();
    if (activeDrivers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No active delivery riders available.')),
      );
      return;
    }
    String selectedId = activeDrivers.first.id;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Assign Delivery Rider'),
          content: DropdownButtonFormField<String>(
            initialValue: selectedId,
            decoration: const InputDecoration(labelText: 'Select Rider'),
            items: [
              for (final d in activeDrivers)
                DropdownMenuItem(
                  value: d.id,
                  child: Text('${d.fullName} (${d.isAvailable ? 'Available' : 'Busy'})'),
                ),
            ],
            onChanged: (val) {
              if (val != null) setDialogState(() => selectedId = val);
            },
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                _performAction('assign-delivery', body: {'delivery_person_id': selectedId});
              },
              child: const Text('Assign'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRejectDialog() async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject Order'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Reason (optional)'),
          maxLines: 2,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AdminTheme.errorRed),
            onPressed: () {
              Navigator.pop(ctx);
              _performAction('reject', body: {'reason': ctrl.text.trim()});
            },
            child: const Text('Reject Order'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    return Scaffold(
      appBar: AppBar(title: Text(detail?['order_reference']?.toString() ?? 'Order Detail')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : detail == null
              ? const Center(child: Text('Could not load order details.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildSummaryCard(detail),
                      const SizedBox(height: 12),
                      _buildActionsCard(detail),
                      const SizedBox(height: 12),
                      _buildItemsCard(detail),
                      if (detail['review'] is Map) ...[
                        const SizedBox(height: 12),
                        _buildReviewCard((detail['review'] as Map).cast<String, dynamic>()),
                      ],
                      const SizedBox(height: 12),
                      _buildHistoryCard(detail),
                    ],
                  ),
                ),
    );
  }

  Widget _buildSummaryCard(Map<String, dynamic> d) {
    final subtotal = (d['subtotal_cents'] as num?)?.toInt() ?? 0;
    final fee = (d['delivery_fee_cents'] as num?)?.toInt() ?? 0;
    final total = (d['total_cents'] as num?)?.toInt() ?? 0;
    final assignment = d['assignment'];
    final driverName = assignment is Map
        ? (assignment['delivery_person_name'] ?? '').toString()
        : (d['delivery_person_name'] ?? '').toString();
    final instructions = (d['customer_instructions'] ?? '').toString();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Status: ${d['order_status'] ?? d['status']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('Customer: ${d['customer_name'] ?? ''} (${d['customer_phone'] ?? ''})'),
            Text('Address: ${d['delivery_address_snapshot'] ?? ''}'),
            if (driverName.isNotEmpty) Text('Assigned Rider: $driverName'),
            if (instructions.isNotEmpty) Text('Instructions: $instructions'),
            const Divider(height: 20),
            Text('Subtotal: ${LkrHelper.format(subtotal)}'),
            Text('Delivery Fee: ${LkrHelper.format(fee)}'),
            Text('Total: ${LkrHelper.format(total)}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Payment: ${d['payment_method'] ?? 'CASH_ON_DELIVERY'} (${d['payment_status'] ?? 'UNPAID'})'),
          ],
        ),
      ),
    );
  }

  Widget _buildActionsCard(Map<String, dynamic> d) {
    final status = (d['order_status'] ?? d['status'] ?? '').toString();
    final buttons = <Widget>[];

    if (status == 'PENDING') {
      buttons.add(FilledButton.icon(
        onPressed: _acting ? null : () => _performAction('accept'),
        icon: const Icon(Icons.check),
        label: const Text('Accept'),
      ));
      buttons.add(OutlinedButton.icon(
        onPressed: _acting ? null : _showRejectDialog,
        icon: const Icon(Icons.close, color: AdminTheme.errorRed),
        label: const Text('Reject', style: TextStyle(color: AdminTheme.errorRed)),
      ));
    } else if (status == 'ACCEPTED') {
      buttons.add(FilledButton.icon(
        onPressed: _acting ? null : () => _performAction('preparing'),
        icon: const Icon(Icons.kitchen),
        label: const Text('Mark Preparing'),
      ));
    } else if (status == 'PREPARING') {
      buttons.add(FilledButton.icon(
        onPressed: _acting ? null : () => _performAction('ready'),
        icon: const Icon(Icons.done_all),
        label: const Text('Mark Ready for Pickup'),
      ));
    }

    if (status == 'ACCEPTED' || status == 'PREPARING' || status == 'READY_FOR_PICKUP') {
      buttons.add(FilledButton.tonalIcon(
        onPressed: _acting ? null : _showAssignDriverDialog,
        icon: const Icon(Icons.delivery_dining),
        label: const Text('Assign Rider'),
      ));
    }

    if (buttons.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Wrap(spacing: 10, runSpacing: 10, children: buttons),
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
            for (final raw in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${raw['quantity']}x ${raw['product_name'] ?? raw['product_name_snapshot'] ?? ''}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if (((raw['discount_percentage_applied'] as num?)?.toInt() ?? 0) > 0)
                            Text(
                              'Offer applied: ${raw['discount_percentage_applied']}% OFF '
                              '(was ${LkrHelper.format((raw['original_unit_price_cents'] as num?)?.toInt() ?? 0)})',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AdminTheme.primaryOrange,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Text(LkrHelper.format((raw['line_total_cents'] as num?)?.toInt() ?? 0)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewCard(Map<String, dynamic> rev) {
    final foodRating = (rev['rating'] as num?)?.toInt() ?? 0;
    final foodComment = (rev['comment'] ?? '').toString().trim();
    final deliveryRating = (rev['delivery_rating'] as num?)?.toInt();
    final deliveryComment = (rev['delivery_comment'] ?? '').toString().trim();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Customer Review',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 8),
            Text(
              'Food Rating: $foodRating / 5 ★',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AdminTheme.primaryOrange,
              ),
            ),
            if (foodComment.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(foodComment),
              ),
            if (deliveryRating != null) ...[
              const Divider(height: 16),
              Text(
                'Delivery Rating: $deliveryRating / 5 ★',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AdminTheme.successGreen,
                ),
              ),
              if (deliveryComment.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(deliveryComment),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryCard(Map<String, dynamic> d) {
    final history = (d['status_history'] as List?) ?? const [];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Status Timeline', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 8),
            for (final h in history)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.timeline, size: 18),
                title: Text('${h['new_status']}'),
                subtitle: Text('${h['note'] ?? ''} • ${h['created_at'] ?? ''}'),
              ),
          ],
        ),
      ),
    );
  }
}
