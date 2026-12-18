import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/customer_auth_provider.dart';
import '../providers/customer_data_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/customer_widgets.dart';
import 'product_detail_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({
    super.key,
    this.initialSearch = '',
    this.initialCategoryId = '',
    this.initialOffersOnly = false,
  });

  final String initialSearch;
  final String initialCategoryId;
  final bool initialOffersOnly;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  late final TextEditingController _searchCtrl;
  late String _selectedCategoryId;
  late bool _offersOnly;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.initialSearch);
    _selectedCategoryId = widget.initialCategoryId;
    _offersOnly = widget.initialOffersOnly;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<CustomerAuthProvider>();
    final data = context.watch<CustomerDataProvider>();
    final query = _searchCtrl.text.trim().toLowerCase();

    final filtered = data.products.where((p) {
      final matchesCat =
          _selectedCategoryId.isEmpty || p.categoryId == _selectedCategoryId;
      final matchesOffer = !_offersOnly || p.offerActive;
      final matchesSearch =
          query.isEmpty ||
          p.name.toLowerCase().contains(query) ||
          p.description.toLowerCase().contains(query) ||
          p.categoryName.toLowerCase().contains(query);
      return matchesCat && matchesOffer && matchesSearch;
    }).toList();

    return Column(
      children: [
        ConnectionStatusBanner(
          isOffline: data.isOffline || !data.isNetworkAvailable,
          isRefreshing: data.isRefreshing,
          lastRefreshedAt: data.lastRefreshedAt,
          hasPendingSync: data.hasPendingChanges,
          isNetworkAvailable: data.isNetworkAvailable,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Search for food and drinks...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      },
                    ),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('All'),
                  selected: _selectedCategoryId.isEmpty && !_offersOnly,
                  selectedColor: CustomerTheme.softPeach,
                  onSelected: (_) => setState(() {
                    _selectedCategoryId = '';
                    _offersOnly = false;
                  }),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  avatar: const Icon(
                    Icons.local_offer_outlined,
                    size: 16,
                    color: CustomerTheme.primaryOrange,
                  ),
                  label: const Text('Offers'),
                  selected: _offersOnly,
                  selectedColor: CustomerTheme.softPeach,
                  onSelected: (_) => setState(() => _offersOnly = !_offersOnly),
                ),
              ),
              for (final cat in data.categories)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: CategoryThumbnail(
                      categoryName: cat.name,
                      imageUrl: auth.api.resolveImageUrl(cat.imageRef),
                      size: 22,
                      borderRadius: 6,
                    ),
                    label: Text(cat.name),
                    selected: _selectedCategoryId == cat.id,
                    selectedColor: CustomerTheme.softPeach,
                    onSelected: (_) => setState(
                      () => _selectedCategoryId = _selectedCategoryId == cat.id
                          ? ''
                          : cat.id,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyStateWidget(
                  icon: Icons.search_off_rounded,
                  title: 'No matching dishes',
                  subtitle:
                      'Try clearing your search or picking another category.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final p = filtered[index];
                    return FoodProductCard(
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
                    );
                  },
                ),
        ),
      ],
    );
  }
}
