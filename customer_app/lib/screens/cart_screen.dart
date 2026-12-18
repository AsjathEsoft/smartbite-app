import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/customer_models.dart';
import '../providers/customer_auth_provider.dart';
import '../providers/customer_data_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/customer_widgets.dart';
import 'checkout_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key, required this.onOrderPlaced});

  final VoidCallback onOrderPlaced;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<CustomerDataProvider>();
    final items = data.cartItems;
    final subtotal = data.cartSubtotalCents;
    final savings = data.cartTotalSavingsCents;
    final fee = items.isEmpty ? 0 : data.deliveryFeeCents;
    final total = subtotal + fee;

    if (items.isEmpty) {
      return const EmptyStateWidget(
        icon: Icons.shopping_cart_outlined,
        title: 'Your cart is empty',
        subtitle: 'Add delicious dishes from the Menu tab to start an order.',
      );
    }

    return Column(
      children: [
        ConnectionStatusBanner(
          isOffline: data.isOffline || !data.isNetworkAvailable,
          isRefreshing: data.isRefreshing,
          lastRefreshedAt: data.lastRefreshedAt,
          hasPendingSync: data.hasPendingChanges,
          isNetworkAvailable: data.isNetworkAvailable,
        ),
        if (data.cartNotices.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Cart Updates',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    TextButton(
                      onPressed: data.clearCartNotices,
                      child: const Text('Dismiss'),
                    ),
                  ],
                ),
                for (final msg in data.cartNotices)
                  Text('• $msg', style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final imgUrl = context
                  .read<CustomerAuthProvider>()
                  .api
                  .resolveImageUrl(item.imageRef);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        FoodImage(
                          productName: item.productName,
                          imageUrl: imgUrl,
                          width: 60,
                          height: 60,
                          borderRadius: 10,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.productName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 3),
                              if (item.offerActive)
                                Wrap(
                                  spacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      LkrHelper.format(item.originalPriceCents),
                                      style: const TextStyle(
                                        color: CustomerTheme.secondaryText,
                                        decoration: TextDecoration.lineThrough,
                                        fontSize: 11,
                                      ),
                                    ),
                                    Text(
                                      '${LkrHelper.format(item.unitPriceCents)} each',
                                      style: const TextStyle(
                                        color: CustomerTheme.charcoal,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: CustomerTheme.primaryOrange,
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        '${item.discountPercentage}% OFF',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              else
                                Text(
                                  '${LkrHelper.format(item.unitPriceCents)} each',
                                  style: const TextStyle(
                                    color: CustomerTheme.secondaryText,
                                    fontSize: 12,
                                  ),
                                ),
                              const SizedBox(height: 4),
                              Text(
                                LkrHelper.format(item.lineTotalCents),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: CustomerTheme.primaryOrange,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IgnorePointer(
                          ignoring: data.isOffline,
                          child: Opacity(
                            opacity: data.isOffline ? 0.5 : 1,
                            child: QuantitySelector(
                              quantity: item.quantity,
                              onDecrement: () => data.updateCartItemQuantity(
                                item.productId,
                                item.quantity - 1,
                              ),
                              onIncrement: () => data.updateCartItemQuantity(
                                item.productId,
                                item.quantity + 1,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 8,
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Subtotal'),
                  Text(LkrHelper.format(subtotal)),
                ],
              ),
              if (savings > 0) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Offer Savings',
                      style: TextStyle(
                        color: CustomerTheme.successGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '- ${LkrHelper.format(savings)}',
                      style: const TextStyle(
                        color: CustomerTheme.successGreen,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Delivery Fee'),
                  Text(LkrHelper.format(fee)),
                ],
              ),
              const Divider(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  Text(
                    LkrHelper.format(total),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                      color: CustomerTheme.primaryOrange,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: CustomerTheme.primaryOrange,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: data.isOffline
                      ? null
                      : () async {
                          final placed = await Navigator.of(context).push<bool>(
                            MaterialPageRoute(
                              builder: (_) => const CheckoutScreen(),
                            ),
                          );
                          if (placed == true) {
                            onOrderPlaced();
                          }
                        },
                  child: Text(
                    data.isOffline
                        ? 'Reconnect to Checkout'
                        : 'Proceed to Checkout',
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
