import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/customer_auth_provider.dart';
import '../providers/customer_data_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/customer_widgets.dart';
import 'product_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenMenu,
    required this.onOpenCart,
  });

  final void Function({String? search, String? categoryId, bool offersOnly})
  onOpenMenu;
  final VoidCallback onOpenCart;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchCtrl = TextEditingController();
  String _selectedCatId = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<CustomerAuthProvider>();
    final data = context.watch<CustomerDataProvider>();
    final name = (auth.user?['full_name'] ?? 'Guest').toString();
    final defaultAddress = data.addresses.isEmpty
        ? 'Add a delivery address in Profile'
        : data.addresses.first.formatted;
    final query = _searchCtrl.text.trim().toLowerCase();

    final visibleProducts = data.products
        .where((p) {
          final matchesCat =
              _selectedCatId.isEmpty || p.categoryId == _selectedCatId;
          final matchesSearch =
              query.isEmpty ||
              p.name.toLowerCase().contains(query) ||
              p.categoryName.toLowerCase().contains(query);
          return matchesCat && matchesSearch;
        })
        .take(8)
        .toList();

    return Column(
      children: [
        ConnectionStatusBanner(
          isOffline: data.isOffline || !data.isNetworkAvailable,
          isRefreshing: data.isRefreshing,
          lastRefreshedAt: data.lastRefreshedAt,
          hasPendingSync: data.hasPendingChanges,
          isNetworkAvailable: data.isNetworkAvailable,
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => data.loadAll(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              children: [
                TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search for food and drinks...',
                    hintStyle: const TextStyle(
                      color: CustomerTheme.secondaryText,
                      fontSize: 14,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: CustomerTheme.secondaryText,
                    ),
                    suffixIcon: _searchCtrl.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (val) => widget.onOpenMenu(search: val.trim()),
                ),
                const SizedBox(height: 14),
                _HeroFoodBanner(
                  customerName: name,
                  addressSummary: defaultAddress,
                  cartCount: data.cartItemCount,
                  onBrowseMenu: () => widget.onOpenMenu(),
                  onOpenCart: widget.onOpenCart,
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Categories',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: CustomerTheme.charcoal,
                      ),
                    ),
                    InkWell(
                      onTap: () => widget.onOpenMenu(),
                      child: const Row(
                        children: [
                          Text(
                            'See All',
                            style: TextStyle(
                              color: CustomerTheme.primaryOrange,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: CustomerTheme.primaryOrange,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 48,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: data.categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final cat = data.categories[index];
                      final selected = _selectedCatId == cat.id;
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          setState(() {
                            _selectedCatId = selected ? '' : cat.id;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
                          decoration: BoxDecoration(
                            color: selected
                                ? CustomerTheme.softPeach
                                : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? CustomerTheme.primaryOrange
                                  : CustomerTheme.border,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CategoryThumbnail(
                                categoryName: cat.name,
                                imageUrl: auth.api.resolveImageUrl(
                                  cat.imageRef,
                                ),
                                size: 32,
                                borderRadius: 10,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                cat.name,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: CustomerTheme.charcoal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (data.offerProducts.isNotEmpty &&
                    _selectedCatId.isEmpty &&
                    query.isEmpty) ...[
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.local_offer_rounded,
                            color: CustomerTheme.primaryOrange,
                            size: 19,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Special Offers',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: CustomerTheme.charcoal,
                            ),
                          ),
                        ],
                      ),
                      InkWell(
                        onTap: () => widget.onOpenMenu(offersOnly: true),
                        child: const Row(
                          children: [
                            Text(
                              'See All',
                              style: TextStyle(
                                color: CustomerTheme.primaryOrange,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: CustomerTheme.primaryOrange,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final p in data.offerProducts.take(4))
                    FoodProductCard(
                      product: p,
                      imageUrl: auth.api.resolveImageUrl(p.imageRef),
                      isFavourite: data.favouriteIds.contains(p.id),
                      cartQuantity: data.quantityInCart(p.id),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ProductDetailScreen(product: p),
                          ),
                        );
                      },
                      onToggleFavourite: () => data.toggleFavourite(p.id),
                      onAdd: () => data.setCartQuantity(
                        p,
                        data.quantityInCart(p.id) + 1,
                      ),
                    ),
                ],
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _selectedCatId.isEmpty
                          ? 'Popular Dishes'
                          : 'Filtered Dishes',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: CustomerTheme.charcoal,
                      ),
                    ),
                    InkWell(
                      onTap: () =>
                          widget.onOpenMenu(categoryId: _selectedCatId),
                      child: const Row(
                        children: [
                          Text(
                            'See All',
                            style: TextStyle(
                              color: CustomerTheme.primaryOrange,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: CustomerTheme.primaryOrange,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (data.isLoading && visibleProducts.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (visibleProducts.isEmpty)
                  const EmptyStateWidget(
                    icon: Icons.fastfood_outlined,
                    title: 'No matching dishes',
                    subtitle:
                        'Try clearing the filter or pull down to refresh.',
                  )
                else
                  for (final p in visibleProducts)
                    FoodProductCard(
                      product: p,
                      imageUrl: auth.api.resolveImageUrl(p.imageRef),
                      isFavourite: data.favouriteIds.contains(p.id),
                      cartQuantity: data.quantityInCart(p.id),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ProductDetailScreen(product: p),
                          ),
                        );
                      },
                      onToggleFavourite: () => data.toggleFavourite(p.id),
                      onAdd: () => data.setCartQuantity(
                        p,
                        data.quantityInCart(p.id) + 1,
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroFoodBanner extends StatelessWidget {
  const _HeroFoodBanner({
    required this.customerName,
    required this.addressSummary,
    required this.cartCount,
    required this.onBrowseMenu,
    required this.onOpenCart,
  });

  final String customerName;
  final String addressSummary;
  final int cartCount;
  final VoidCallback onBrowseMenu;
  final VoidCallback onOpenCart;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFF7A18), Color(0xFFFF5E00)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ayubowan, $customerName!',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Good Food. Quick Delivery.\nOrder fresh Sri Lankan & fast-food favourites.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: Colors.white70,
                        size: 13,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          addressSummary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ElevatedButton.icon(
                        onPressed: onBrowseMenu,
                        icon: const Icon(Icons.restaurant_rounded, size: 16),
                        label: const Text(
                          'Browse Menu',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: CustomerTheme.primaryOrange,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                      if (cartCount > 0)
                        OutlinedButton(
                          onPressed: onOpenCart,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white70),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          child: Text(
                            'View Cart ($cartCount)',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 112,
                height: 124,
                child: Image.asset(
                  'assets/images/hero_banner_food.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Image.asset(
                    'assets/images/prod_3_cheese_burger.jpg',
                    fit: BoxFit.cover,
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
