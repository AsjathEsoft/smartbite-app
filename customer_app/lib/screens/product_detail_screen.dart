import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/customer_models.dart';
import '../providers/customer_auth_provider.dart';
import '../providers/customer_data_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/customer_widgets.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.product});

  final CustomerProduct product;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int _qty = 1;

  @override
  void initState() {
    super.initState();
    final existing = context.read<CustomerDataProvider>().quantityInCart(widget.product.id);
    if (existing > 0) _qty = existing;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<CustomerAuthProvider>();
    final data = context.watch<CustomerDataProvider>();
    final p = data.products.firstWhere(
      (item) => item.id == widget.product.id,
      orElse: () => widget.product,
    );
    final imageUrl = auth.api.resolveImageUrl(p.imageRef);
    final isFav = data.favouriteIds.contains(p.id);

    return Scaffold(
      appBar: AppBar(
        title: Text(p.name),
        actions: [
          IconButton(
            icon: Icon(isFav ? Icons.favorite : Icons.favorite_border),
            onPressed: () => data.toggleFavourite(p.id),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Stack(
            children: [
              FoodImage(
                productName: p.name,
                imageUrl: imageUrl,
                width: double.infinity,
                height: 224,
                borderRadius: 16,
              ),
              if (p.offerActive)
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: CustomerTheme.primaryOrange,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${p.discountPercentage}% OFF',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            p.categoryName,
            style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 4),
          Text(p.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (p.offerActive) ...[
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  LkrHelper.format(p.effectivePriceCents),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: CustomerTheme.primaryOrange,
                  ),
                ),
                Text(
                  LkrHelper.format(p.originalPriceCents),
                  style: const TextStyle(
                    fontSize: 15,
                    decoration: TextDecoration.lineThrough,
                    color: CustomerTheme.secondaryText,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: CustomerTheme.successGreen.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Save ${LkrHelper.format(p.discountAmountCents)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: CustomerTheme.successGreen,
                    ),
                  ),
                ),
              ],
            ),
            if (p.offerEndDate != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Offer valid until ${p.offerEndDate}',
                  style: const TextStyle(fontSize: 12, color: CustomerTheme.secondaryText),
                ),
              ),
          ] else
            Text(
              LkrHelper.format(p.effectivePriceCents),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: CustomerTheme.primaryOrange,
              ),
            ),
          const SizedBox(height: 12),
          Text(
            p.description.isEmpty ? 'Freshly prepared to order at SmartBite.' : p.description,
            style: const TextStyle(fontSize: 15, height: 1.4),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              const Text('Quantity:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              const SizedBox(width: 14),
              QuantitySelector(
                quantity: _qty,
                onDecrement: () {
                  if (_qty > 1) setState(() => _qty--);
                },
                onIncrement: () => setState(() => _qty++),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: CustomerTheme.primaryOrange,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: !p.isAvailable
                ? null
                : () async {
                    final ok = await data.setCartQuantity(p, _qty);
                    if (!context.mounted) return;
                    if (ok) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('${p.name} added to cart.')),
                      );
                      Navigator.pop(context);
                    }
                  },
            child: Text(
              p.isAvailable
                  ? 'Add to Cart • ${LkrHelper.format(p.effectivePriceCents * _qty)}'
                  : 'Currently Unavailable',
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ),
      ),
    );
  }
}
