import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/admin_data_provider.dart';
import '../theme/app_theme.dart';
import 'order_detail_screen.dart';

class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key});

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  String _search = '';
  int? _ratingFilter;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    await context
        .read<AdminDataProvider>()
        .loadReviews(search: _search, rating: _ratingFilter);
    if (mounted) setState(() => _loading = false);
  }

  String _formatDate(dynamic raw) {
    final s = (raw ?? '').toString();
    if (s.length >= 16) return s.substring(0, 16).replaceFirst('T', ' ');
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AdminDataProvider>();
    final summary = data.reviewsSummary;
    final totalReviews = (summary['total_reviews'] as num?)?.toInt() ?? data.reviews.length;
    final avgFood = summary['average_food_rating'] as num?;
    final avgDelivery = summary['average_delivery_rating'] as num?;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer Reviews'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ],
      ),
      body: Column(
        children: [
          // Summary banner
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Card(
              color: AdminTheme.adminAccent,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: Row(
                  children: [
                    _SummaryMetric(
                      label: 'Total Reviews',
                      value: '$totalReviews',
                    ),
                    _divider(),
                    _SummaryMetric(
                      label: 'Avg Food',
                      value: avgFood != null ? '${avgFood.toStringAsFixed(1)} ★' : 'No ratings',
                    ),
                    _divider(),
                    _SummaryMetric(
                      label: 'Avg Delivery',
                      value: avgDelivery != null
                          ? '${avgDelivery.toStringAsFixed(1)} ★'
                          : 'No ratings',
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Search input
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search order ref, customer, or rider...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (v) {
                _search = v;
                _refresh();
              },
            ),
          ),

          // Rating filter chips
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _ratingFilter == null,
                  onSelected: (_) {
                    setState(() => _ratingFilter = null);
                    _refresh();
                  },
                ),
                for (final star in [5, 4, 3, 2, 1])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text('$star ★'),
                      selected: _ratingFilter == star,
                      onSelected: (_) {
                        setState(() => _ratingFilter = _ratingFilter == star ? null : star);
                        _refresh();
                      },
                    ),
                  ),
              ],
            ),
          ),

          // Review list
          Expanded(
            child: _loading && data.reviews.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : data.reviews.isEmpty
                    ? const Center(
                        child: Text(
                          'No customer reviews match this filter.',
                          style: TextStyle(color: AdminTheme.secondaryText),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _refresh,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                          itemCount: data.reviews.length,
                          itemBuilder: (context, idx) {
                            final rev = data.reviews[idx];
                            final orderId = (rev['order_id'] ?? '').toString();
                            final orderRef = (rev['order_reference'] ?? '').toString();
                            final customerName = (rev['customer_name'] ?? '').toString();
                            final riderName = (rev['delivery_person_name'] ?? '').toString();
                            final foodRating = (rev['rating'] as num?)?.toInt() ?? 0;
                            final foodComment = (rev['comment'] ?? '').toString().trim();
                            final deliveryRating = (rev['delivery_rating'] as num?)?.toInt();
                            final deliveryComment =
                                (rev['delivery_comment'] ?? '').toString().trim();
                            final dateLabel = _formatDate(rev['updated_at'] ?? rev['created_at']);

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Card(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: orderId.isEmpty
                                      ? null
                                      : () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => OrderDetailScreen(orderId: orderId),
                                            ),
                                          ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFEEF4FF),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                orderRef,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 12,
                                                  color: AdminTheme.adminAccent,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                customerName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 14,
                                                  color: AdminTheme.charcoal,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              dateLabel,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AdminTheme.secondaryText,
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (riderName.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              const Icon(Icons.delivery_dining_outlined,
                                                  size: 15, color: AdminTheme.secondaryText),
                                              const SizedBox(width: 5),
                                              Text(
                                                'Rider: $riderName',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: AdminTheme.secondaryText,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                        const SizedBox(height: 10),
                                        // Food Rating Row
                                        _RatingBlock(
                                          label: 'Food Rating',
                                          rating: foodRating,
                                          comment: foodComment.isEmpty
                                              ? 'No food comment written.'
                                              : foodComment,
                                          accentColor: AdminTheme.primaryOrange,
                                          bgColor: AdminTheme.softPeach,
                                        ),
                                        const SizedBox(height: 8),
                                        // Delivery Rating Row
                                        if (deliveryRating != null)
                                          _RatingBlock(
                                            label: 'Delivery Rating',
                                            rating: deliveryRating,
                                            comment: deliveryComment.isEmpty
                                                ? 'No delivery comment written.'
                                                : deliveryComment,
                                            accentColor: AdminTheme.successGreen,
                                            bgColor: AdminTheme.softGreen,
                                          )
                                        else
                                          const Text(
                                            'Delivery Rating: Not submitted yet',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AdminTheme.secondaryText,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _divider() {
    return Container(
      width: 1,
      height: 30,
      color: Colors.white24,
      margin: const EdgeInsets.symmetric(horizontal: 8),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _RatingBlock extends StatelessWidget {
  const _RatingBlock({
    required this.label,
    required this.rating,
    required this.comment,
    required this.accentColor,
    required this.bgColor,
  });

  final String label;
  final int rating;
  final String comment;
  final Color accentColor;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: accentColor,
                ),
              ),
              const SizedBox(width: 8),
              for (int i = 1; i <= 5; i++)
                Icon(
                  i <= rating ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 16,
                  color: accentColor,
                ),
              const SizedBox(width: 4),
              Text(
                '$rating/5',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            comment,
            style: const TextStyle(fontSize: 12, color: AdminTheme.charcoal),
          ),
        ],
      ),
    );
  }
}
