import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/customer_models.dart';
import '../providers/customer_data_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/customer_widgets.dart';

class CustomerOrderDetailScreen extends StatefulWidget {
  const CustomerOrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  State<CustomerOrderDetailScreen> createState() => _CustomerOrderDetailScreenState();
}

class _CustomerOrderDetailScreenState extends State<CustomerOrderDetailScreen> {
  Map<String, dynamic>? _detail;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await context.read<CustomerDataProvider>().getOrderDetail(widget.orderId);
    if (!mounted) return;
    setState(() {
      _detail = res;
      _loading = false;
    });
  }

  Future<void> _showReviewDialog({
    required bool hasCompletedRider,
    String riderName = '',
    int initialFoodRating = 5,
    String initialFoodComment = '',
    int? initialDeliveryRating,
    String initialDeliveryComment = '',
  }) async {
    int foodRating = initialFoodRating;
    int? deliveryRating =
        initialDeliveryRating ?? (hasCompletedRider ? 5 : null);
    final foodCtrl = TextEditingController(text: initialFoodComment);
    final deliveryCtrl = TextEditingController(text: initialDeliveryComment);
    bool submitting = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: !submitting,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text(
            'Rate Your Order & Delivery',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- Food & Order Rating ---
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: CustomerTheme.softPeach,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.restaurant_rounded,
                              size: 18, color: CustomerTheme.primaryOrange),
                          SizedBox(width: 6),
                          Text(
                            'Food & Order Quality *',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: CustomerTheme.charcoal,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (int i = 1; i <= 5; i++)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                i <= foodRating
                                    ? Icons.star_rounded
                                    : Icons.star_border_rounded,
                                color: CustomerTheme.primaryOrange,
                                size: 30,
                              ),
                              onPressed: submitting
                                  ? null
                                  : () => setDialogState(() => foodRating = i),
                            ),
                        ],
                      ),
                      TextField(
                        controller: foodCtrl,
                        enabled: !submitting,
                        decoration: const InputDecoration(
                          labelText: 'Food Feedback (optional)',
                          hintText: 'How was the taste, temperature, and packaging?',
                          isDense: true,
                        ),
                        maxLines: 2,
                      ),
                    ],
                  ),
                ),

                // --- Delivery Service Rating ---
                if (hasCompletedRider) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: CustomerTheme.successGreen.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.delivery_dining_rounded,
                                size: 18, color: CustomerTheme.successGreen),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                riderName.isNotEmpty
                                    ? 'Delivery Service ($riderName)'
                                    : 'Delivery Service Rating',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: CustomerTheme.charcoal,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (int i = 1; i <= 5; i++)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  i <= (deliveryRating ?? 0)
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  color: CustomerTheme.successGreen,
                                  size: 30,
                                ),
                                onPressed: submitting
                                    ? null
                                    : () => setDialogState(() => deliveryRating = i),
                              ),
                          ],
                        ),
                        TextField(
                          controller: deliveryCtrl,
                          enabled: !submitting,
                          decoration: const InputDecoration(
                            labelText: 'Delivery Feedback (optional)',
                            hintText: 'How was the delivery speed and politeness?',
                            isDense: true,
                          ),
                          maxLines: 2,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: CustomerTheme.primaryOrange,
              ),
              onPressed: submitting
                  ? null
                  : () async {
                      setDialogState(() => submitting = true);
                      final data = context.read<CustomerDataProvider>();
                      final messenger = ScaffoldMessenger.of(context);
                      final ok = await data.submitReview(
                        widget.orderId,
                        foodRating,
                        foodCtrl.text,
                        deliveryRating: hasCompletedRider ? deliveryRating : null,
                        deliveryComment: hasCompletedRider ? deliveryCtrl.text : null,
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (ok) {
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Thank you for your review!'),
                            backgroundColor: CustomerTheme.successGreen,
                          ),
                        );
                        if (mounted) _load();
                      } else {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(data.error ?? 'Could not save review.'),
                            backgroundColor: CustomerTheme.errorRed,
                          ),
                        );
                      }
                    },
              child: submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Submit Review'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    final data = context.read<CustomerDataProvider>();

    final assignment = detail?['assignment'] is Map
        ? (detail!['assignment'] as Map).cast<String, dynamic>()
        : null;
    final riderName = (assignment?['delivery_person_name'] ?? '').toString().trim();
    final review = detail?['review'] is Map
        ? (detail!['review'] as Map).cast<String, dynamic>()
        : null;
    final isDelivered = (detail?['order_status'] ?? detail?['status']) == 'DELIVERED';
    final hasCompletedRider = assignment != null ||
        (review != null && (review['delivery_person_id'] ?? '').toString().isNotEmpty);

    return Scaffold(
      appBar: AppBar(title: Text(detail?['order_reference']?.toString() ?? 'Order Tracking')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : detail == null
              ? const Center(child: Text('Could not load order details.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Order Progress',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              const SizedBox(height: 10),
                              OrderStatusTimeline(
                                status: (detail['order_status'] ?? detail['status'] ?? 'PENDING')
                                    .toString(),
                                statusHistory: (detail['status_history'] as List?) ?? const [],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Delivery Address: ${detail['delivery_address_snapshot'] ?? ''}'),
                              if (assignment != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Rider: $riderName (${assignment['delivery_person_phone'] ?? ''})',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ],
                              const SizedBox(height: 4),
                              Text(
                                'Payment: ${detail['payment_method'] ?? 'COD'} (${detail['payment_status'] ?? 'UNPAID'})',
                              ),
                              const Divider(height: 18),
                              for (final item in ((detail['items'] as List?) ?? const []))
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
                                              '${item['quantity']}x ${item['product_name'] ?? item['product_name_snapshot'] ?? ''}',
                                              style: const TextStyle(fontWeight: FontWeight.w600),
                                            ),
                                            if (((item['discount_percentage_applied'] as num?)
                                                        ?.toInt() ??
                                                    0) >
                                                0)
                                              Text(
                                                '${item['discount_percentage_applied']}% OFF applied',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: CustomerTheme.primaryOrange,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Text(LkrHelper.format(
                                          (item['line_total_cents'] as num?)?.toInt() ?? 0)),
                                    ],
                                  ),
                                ),
                              const Divider(height: 18),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Total',
                                      style: TextStyle(fontWeight: FontWeight.bold)),
                                  Text(
                                    LkrHelper.format(
                                        (detail['total_cents'] as num?)?.toInt() ?? 0),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: CustomerTheme.primaryOrange,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (review != null) ...[
                        const SizedBox(height: 12),
                        _SavedReviewCard(review: review, riderName: riderName),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          if ((detail['order_status'] ?? detail['status']) == 'PENDING')
                            OutlinedButton.icon(
                              onPressed: () async {
                                final ok = await data.cancelOrder(widget.orderId);
                                if (!mounted) return;
                                if (ok) _load();
                              },
                              icon: const Icon(Icons.cancel_outlined,
                                  color: CustomerTheme.errorRed),
                              label: const Text(
                                'Cancel Order',
                                style: TextStyle(color: CustomerTheme.errorRed),
                              ),
                            ),
                          if (isDelivered)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: CustomerTheme.primaryOrange,
                              ),
                              onPressed: () {
                                _showReviewDialog(
                                  hasCompletedRider: hasCompletedRider,
                                  riderName: riderName,
                                  initialFoodRating:
                                      (review?['rating'] as num?)?.toInt() ?? 5,
                                  initialFoodComment:
                                      (review?['comment'] ?? '').toString(),
                                  initialDeliveryRating:
                                      (review?['delivery_rating'] as num?)?.toInt(),
                                  initialDeliveryComment:
                                      (review?['delivery_comment'] ?? '').toString(),
                                );
                              },
                              icon: const Icon(Icons.star_rounded),
                              label: Text(review != null ? 'Edit Review' : 'Leave Review'),
                            ),
                          FilledButton.tonalIcon(
                            onPressed: () async {
                              final ok = await data.reorderFromDetail(detail);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(ok
                                      ? 'Items added back to your cart!'
                                      : 'Could not reorder.'),
                                ),
                              );
                            },
                            icon: const Icon(Icons.replay),
                            label: const Text('Reorder'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
    );
  }
}

class _SavedReviewCard extends StatelessWidget {
  const _SavedReviewCard({required this.review, required this.riderName});

  final Map<String, dynamic> review;
  final String riderName;

  @override
  Widget build(BuildContext context) {
    final foodRating = (review['rating'] as num?)?.toInt() ?? 0;
    final foodComment = (review['comment'] ?? '').toString().trim();
    final deliveryRating = (review['delivery_rating'] as num?)?.toInt();
    final deliveryComment = (review['delivery_comment'] ?? '').toString().trim();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your Review',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('Food: ', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                for (int i = 1; i <= 5; i++)
                  Icon(
                    i <= foodRating ? Icons.star_rounded : Icons.star_border_rounded,
                    size: 17,
                    color: CustomerTheme.primaryOrange,
                  ),
                const SizedBox(width: 6),
                Text(
                  '$foodRating/5',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: CustomerTheme.primaryOrange,
                  ),
                ),
              ],
            ),
            if (foodComment.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  foodComment,
                  style: const TextStyle(fontSize: 13, color: CustomerTheme.charcoal),
                ),
              ),
            if (deliveryRating != null) ...[
              const Divider(height: 16),
              Row(
                children: [
                  Text(
                    riderName.isNotEmpty ? 'Delivery ($riderName): ' : 'Delivery: ',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  for (int i = 1; i <= 5; i++)
                    Icon(
                      i <= deliveryRating ? Icons.star_rounded : Icons.star_border_rounded,
                      size: 17,
                      color: CustomerTheme.successGreen,
                    ),
                  const SizedBox(width: 6),
                  Text(
                    '$deliveryRating/5',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: CustomerTheme.successGreen,
                    ),
                  ),
                ],
              ),
              if (deliveryComment.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    deliveryComment,
                    style: const TextStyle(fontSize: 13, color: CustomerTheme.charcoal),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
