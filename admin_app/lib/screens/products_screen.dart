import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/admin_models.dart';
import '../providers/admin_data_provider.dart';
import '../theme/app_theme.dart';
import 'product_form_screen.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  String _search = '';
  String? _selectedCategoryId;
  bool _offersOnly = false;

  Future<void> _openProductForm({AdminProduct? existing}) async {
    final data = context.read<AdminDataProvider>();
    if (data.categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please create a category first.')),
      );
      return;
    }
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ProductFormScreen(existing: existing),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AdminDataProvider>();
    final visibleProducts = _offersOnly
        ? data.products.where((p) => p.offerActive || p.discountEnabled).toList()
        : data.products;

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search products...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (v) {
                _search = v;
                data.loadProducts(categoryId: _selectedCategoryId, search: _search);
              },
            ),
          ),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _selectedCategoryId == null && !_offersOnly,
                  onSelected: (_) {
                    setState(() {
                      _selectedCategoryId = null;
                      _offersOnly = false;
                    });
                    data.loadProducts(search: _search);
                  },
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: const Icon(Icons.local_offer_outlined, size: 15),
                  label: const Text('Offers'),
                  selected: _offersOnly,
                  onSelected: (_) {
                    setState(() => _offersOnly = !_offersOnly);
                  },
                ),
                ...data.categories.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text(c.name),
                      selected: _selectedCategoryId == c.id,
                      onSelected: (_) {
                        setState(() => _selectedCategoryId =
                            _selectedCategoryId == c.id ? null : c.id);
                        data.loadProducts(categoryId: _selectedCategoryId, search: _search);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: visibleProducts.isEmpty
                ? const Center(child: Text('No products found.'))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                    itemCount: visibleProducts.length,
                    itemBuilder: (context, idx) {
                      final p = visibleProducts[idx];
                      final imgUrl = data.resolveImageUrl(p.imageRef);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _openProductForm(existing: p),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              child: Row(
                                children: [
                                  _AdminProductThumbnail(
                                    imageUrl: imgUrl,
                                    isAvailable: p.isAvailable,
                                    discountPct: p.offerActive ? p.discountPercentage : 0,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                            color: AdminTheme.charcoal,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          p.categoryName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AdminTheme.secondaryText,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            if (p.offerActive) ...[
                                              Text(
                                                LkrHelper.format(p.originalPriceCents),
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  decoration: TextDecoration.lineThrough,
                                                  color: AdminTheme.secondaryText,
                                                ),
                                              ),
                                              Text(
                                                LkrHelper.format(p.effectivePriceCents),
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w800,
                                                  color: AdminTheme.primaryOrange,
                                                ),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                    horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: AdminTheme.primaryOrange,
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  '${p.discountPercentage}% OFF',
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                            ] else
                                              Text(
                                                LkrHelper.format(p.originalPriceCents),
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: AdminTheme.primaryOrange,
                                                ),
                                              ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 7, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: p.isAvailable
                                                    ? AdminTheme.softGreen
                                                    : AdminTheme.errorRed.withValues(alpha: 0.1),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                p.isAvailable ? 'Available' : 'Off',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: p.isAvailable
                                                      ? AdminTheme.successGreen
                                                      : AdminTheme.errorRed,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    onSelected: (action) async {
                                      if (action == 'edit') {
                                        await _openProductForm(existing: p);
                                      } else if (action == 'delete') {
                                        await data.deleteProduct(p.id);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                                      PopupMenuItem(
                                          value: 'delete', child: Text('Delete / Deactivate')),
                                    ],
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
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'admin_product_fab',
        backgroundColor: AdminTheme.primaryOrange,
        foregroundColor: Colors.white,
        onPressed: () => _openProductForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add Product'),
      ),
    );
  }
}

class _AdminProductThumbnail extends StatelessWidget {
  const _AdminProductThumbnail({
    required this.imageUrl,
    required this.isAvailable,
    required this.discountPct,
  });

  final String? imageUrl;
  final bool isAvailable;
  final int discountPct;

  @override
  Widget build(BuildContext context) {
    Widget fallback() {
      return Container(
        width: 58,
        height: 58,
        color: isAvailable ? AdminTheme.softPeach : const Color(0xFFF2F4F7),
        child: Icon(
          Icons.room_service_outlined,
          color: isAvailable ? AdminTheme.primaryOrange : AdminTheme.secondaryText,
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 58,
        height: 58,
        child: imageUrl != null
            ? Image.network(
                imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback(),
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : fallback(),
              )
            : fallback(),
      ),
    );
  }
}
