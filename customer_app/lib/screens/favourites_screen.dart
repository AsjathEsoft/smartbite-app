import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/customer_auth_provider.dart';
import '../providers/customer_data_provider.dart';
import '../widgets/customer_widgets.dart';
import 'product_detail_screen.dart';

class FavouritesScreen extends StatelessWidget {
  const FavouritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<CustomerAuthProvider>();
    final data = context.watch<CustomerDataProvider>();
    final favs = data.favouriteProducts;

    return Scaffold(
      appBar: AppBar(title: const Text('Favourite Dishes')),
      body: favs.isEmpty
          ? const EmptyStateWidget(
              icon: Icons.favorite_border,
              title: 'No favourites yet',
              subtitle: 'Tap the heart icon on any dish to save it here.',
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: favs.length,
              itemBuilder: (context, index) {
                final p = favs[index];
                return FoodProductCard(
                  product: p,
                  imageUrl: auth.api.resolveImageUrl(p.imageRef),
                  isFavourite: true,
                  cartQuantity: data.quantityInCart(p.id),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => ProductDetailScreen(product: p)),
                    );
                  },
                  onToggleFavourite: () => data.toggleFavourite(p.id),
                  onAdd: () => data.setCartQuantity(p, data.quantityInCart(p.id) + 1),
                );
              },
            ),
    );
  }
}
