import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/delivery_data_provider.dart';
import '../theme/app_theme.dart';
import 'assignment_detail_screen.dart';

class DeliveryFeedbackScreen extends StatefulWidget {
  const DeliveryFeedbackScreen({super.key});

  @override
  State<DeliveryFeedbackScreen> createState() => _DeliveryFeedbackScreenState();
}

class _DeliveryFeedbackScreenState extends State<DeliveryFeedbackScreen> {
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      await context.read<DeliveryDataProvider>().loadReviews();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _formatDate(dynamic raw) {
    final s = (raw ?? '').toString();
    if (s.length >= 16) return s.substring(0, 16).replaceFirst('T', ' ');
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DeliveryDataProvider>();
    final summary = data.reviewsSummary;
    final avgRating = summary['average_delivery_rating'] as num?;
    final totalCount =
        (summary['total_delivery_reviews'] as num?)?.toInt() ?? data.reviews.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer Feedback'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refresh,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // --- Rider Rating Summary Card ---
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [DeliveryTheme.primaryGreen, DeliveryTheme.darkGreen],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.star_rounded, color: Colors.amber, size: 34),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Your Delivery Rating',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          avgRating != null && totalCount > 0
                              ? '${avgRating.toStringAsFixed(1)} / 5.0 ★'
                              : 'No ratings yet',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          totalCount == 0
                              ? 'Completed deliveries rated by customers appear here.'
                              : 'Based on $totalCount delivery ${totalCount == 1 ? 'review' : 'reviews'}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Recent Delivery Reviews',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: DeliveryTheme.charcoal,
              ),
            ),
            const SizedBox(height: 10),
            if (_loading && data.reviews.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (data.reviews.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: DeliveryTheme.lightGreen,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.rate_review_outlined,
                          color: DeliveryTheme.darkGreen,
                          size: 30,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No delivery feedback yet',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: DeliveryTheme.charcoal,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Once customers rate your completed deliveries, their delivery star ratings and comments will appear here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: DeliveryTheme.secondaryText),
                      ),
                    ],
                  ),
                ),
              )
            else
              for (final rev in data.reviews)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: (rev['assignment_id'] ?? '').toString().isEmpty
                          ? null
                          : () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AssignmentDetailScreen(
                                    assignmentId: rev['assignment_id'].toString(),
                                  ),
                                ),
                              );
                            },
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: DeliveryTheme.lightGreen,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Order ${rev['order_reference'] ?? ''}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                      color: DeliveryTheme.darkGreen,
                                    ),
                                  ),
                                ),
                                Text(
                                  _formatDate(rev['updated_at'] ?? rev['created_at']),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: DeliveryTheme.secondaryText,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                for (int i = 1; i <= 5; i++)
                                  Icon(
                                    i <= ((rev['delivery_rating'] as num?)?.toInt() ?? 0)
                                        ? Icons.star_rounded
                                        : Icons.star_border_rounded,
                                    size: 20,
                                    color: DeliveryTheme.primaryOrange,
                                  ),
                                const SizedBox(width: 6),
                                Text(
                                  '${rev['delivery_rating'] ?? 0}/5',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: DeliveryTheme.charcoal,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              (rev['delivery_comment'] ?? '').toString().trim().isEmpty
                                  ? 'Customer rated your delivery without a written comment.'
                                  : rev['delivery_comment'].toString(),
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: DeliveryTheme.charcoal,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
