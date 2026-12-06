import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/customer_models.dart';
import '../theme/app_theme.dart';

class CategoryIconHelper {
  CategoryIconHelper._();

  static IconData iconFor(String categoryName) {
    final lower = categoryName.toLowerCase();
    if (lower.contains('burger')) return Icons.lunch_dining_outlined;
    if (lower.contains('pizza')) return Icons.local_pizza_outlined;
    if (lower.contains('rice')) return Icons.rice_bowl_outlined;
    if (lower.contains('kottu')) return Icons.soup_kitchen_outlined;
    if (lower.contains('noodle')) return Icons.ramen_dining_outlined;
    if (lower.contains('snack')) return Icons.fastfood_outlined;
    if (lower.contains('dessert') || lower.contains('cake')) return Icons.cake_outlined;
    if (lower.contains('juice')) return Icons.local_bar_outlined;
    if (lower.contains('drink')) return Icons.local_drink_outlined;
    if (lower.contains('tea') || lower.contains('coffee')) return Icons.local_cafe_outlined;
    return Icons.restaurant_menu_outlined;
  }
}

class ConnectionStatusBanner extends StatelessWidget {
  const ConnectionStatusBanner({
    super.key,
    required this.isOffline,
    this.isRefreshing = false,
    this.lastRefreshedAt,
  });

  final bool isOffline;
  final bool isRefreshing;
  final DateTime? lastRefreshedAt;

  @override
  Widget build(BuildContext context) {
    if (!isOffline && !isRefreshing) {
      return const SizedBox.shrink();
    }
    final timeStr = lastRefreshedAt == null
        ? ''
        : ' (Last sync: ${lastRefreshedAt!.hour.toString().padLeft(2, '0')}:${lastRefreshedAt!.minute.toString().padLeft(2, '0')})';
    final bg = isOffline ? const Color(0xFFFFF3CD) : CustomerTheme.softPeach;
    final fg = isOffline ? const Color(0xFF7A4F01) : CustomerTheme.deepNavy;
    final text = isRefreshing && !isOffline
        ? 'Refreshing menu & orders...'
        : 'Offline — Showing cached SQLite data$timeStr';

    return Container(
      width: double.infinity,
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Icon(isOffline ? Icons.cloud_off_rounded : Icons.sync_rounded, size: 17, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12, color: fg, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared disk-cached image downloader keyed by URL so updated backend URLs
/// automatically fetch and cache fresh images without stale collisions.
Future<File?> _loadCachedNetworkImage(String imageUrl) async {
  if (imageUrl.trim().isEmpty) return null;
  try {
    final dbDir = await getDatabasesPath();
    final cacheDir = Directory(p.join(dbDir, 'image_cache'));
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    final uri = Uri.tryParse(imageUrl);
    final rawBase = uri != null && uri.pathSegments.isNotEmpty
        ? uri.pathSegments.last.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')
        : 'img';
    final safeName = '${imageUrl.hashCode.abs()}_$rawBase';
    final file = File(p.join(cacheDir.path, safeName));
    if (await file.exists() && await file.length() > 0) {
      return file;
    }
    final res = await http.get(Uri.parse(imageUrl)).timeout(const Duration(seconds: 6));
    if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
      await file.writeAsBytes(res.bodyBytes);
      return file;
    }
  } catch (_) {}
  return null;
}

class FoodImage extends StatefulWidget {
  const FoodImage({
    super.key,
    required this.productName,
    required this.imageUrl,
    this.width = 92,
    this.height = 78,
    this.borderRadius = 12,
  });

  final String productName;
  final String imageUrl;
  final double width;
  final double height;
  final double borderRadius;

  static String? assetForProduct(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('crispy') && lower.contains('burger')) {
      return 'assets/images/prod_2_crispy_chicken_burger.jpg';
    }
    if (lower.contains('cheese') && lower.contains('burger')) {
      return 'assets/images/prod_3_cheese_burger.jpg';
    }
    if (lower.contains('burger')) return 'assets/images/prod_1_chicken_burger.jpg';
    if (lower.contains('veg') && lower.contains('pizza')) {
      return 'assets/images/prod_5_vegetable_pizza.jpg';
    }
    if (lower.contains('pizza')) return 'assets/images/prod_4_chicken_pizza.jpg';
    if (lower.contains('seafood') && lower.contains('rice')) {
      return 'assets/images/prod_7_seafood_fried_rice.jpg';
    }
    if (lower.contains('fried rice') || lower.contains('rice')) {
      return 'assets/images/prod_6_chicken_fried_rice.jpg';
    }
    if (lower.contains('cheese') && lower.contains('kottu')) {
      return 'assets/images/prod_9_cheese_kottu.jpg';
    }
    if (lower.contains('kottu')) return 'assets/images/prod_8_chicken_kottu.jpg';
    if (lower.contains('veg') && lower.contains('noodle')) {
      return 'assets/images/prod_10_vegetable_noodles.jpg';
    }
    if (lower.contains('noodle')) return 'assets/images/prod_11_chicken_noodles.jpg';
    if (lower.contains('fries')) return 'assets/images/prod_12_french_fries.jpg';
    if (lower.contains('roll')) return 'assets/images/prod_13_chicken_rolls.jpg';
    if (lower.contains('cake')) return 'assets/images/prod_14_chocolate_cake.jpg';
    if (lower.contains('ice cream')) return 'assets/images/prod_15_vanilla_ice_cream.jpg';
    if (lower.contains('mango')) return 'assets/images/prod_16_mango_juice.jpg';
    if (lower.contains('orange')) return 'assets/images/prod_17_orange_juice.jpg';
    if (lower.contains('watermelon')) return 'assets/images/prod_18_watermelon_juice.jpg';
    if (lower.contains('cola')) return 'assets/images/prod_19_sparkling_cola.jpg';
    if (lower.contains('ginger')) return 'assets/images/prod_20_ginger_beer.jpg';
    if (lower.contains('coffee')) return 'assets/images/prod_21_iced_coffee.jpg';
    if (lower.contains('tea')) return 'assets/images/prod_22_ceylon_milk_tea.jpg';
    return null;
  }

  @override
  State<FoodImage> createState() => _FoodImageState();
}

class _FoodImageState extends State<FoodImage> {
  File? _cachedFile;
  String _loadedUrl = '';

  @override
  void initState() {
    super.initState();
    _resolveCache();
  }

  @override
  void didUpdateWidget(covariant FoodImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _cachedFile = null;
      _loadedUrl = '';
      _resolveCache();
    }
  }

  Future<void> _resolveCache() async {
    final targetUrl = widget.imageUrl.trim();
    if (targetUrl.isEmpty) return;
    final file = await _loadCachedNetworkImage(targetUrl);
    if (!mounted) return;
    if (widget.imageUrl.trim() == targetUrl && file != null) {
      setState(() {
        _cachedFile = file;
        _loadedUrl = targetUrl;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasRemoteUrl = widget.imageUrl.trim().isNotEmpty;
    final asset = hasRemoteUrl ? FoodImage.assetForProduct(widget.productName) : null;

    Widget content;
    if (_cachedFile != null && _loadedUrl == widget.imageUrl.trim()) {
      content = Image.file(
        _cachedFile!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(asset),
      );
    } else if (hasRemoteUrl) {
      content = Image.network(
        widget.imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(asset),
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : _fallback(asset),
      );
    } else {
      content = _iconPlaceholder();
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Container(
        width: widget.width,
        height: widget.height,
        color: CustomerTheme.softPeach,
        child: content,
      ),
    );
  }

  Widget _fallback(String? asset) {
    if (asset != null) {
      return Image.asset(
        asset,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _iconPlaceholder(),
      );
    }
    return _iconPlaceholder();
  }

  Widget _iconPlaceholder() {
    return const Center(
      child: Icon(
        Icons.restaurant_rounded,
        color: CustomerTheme.primaryOrange,
        size: 30,
      ),
    );
  }
}

class CategoryThumbnail extends StatefulWidget {
  const CategoryThumbnail({
    super.key,
    required this.categoryName,
    required this.imageUrl,
    this.size = 26,
    this.borderRadius = 8,
  });

  final String categoryName;
  final String imageUrl;
  final double size;
  final double borderRadius;

  @override
  State<CategoryThumbnail> createState() => _CategoryThumbnailState();
}

class _CategoryThumbnailState extends State<CategoryThumbnail> {
  File? _cachedFile;
  String _loadedUrl = '';

  @override
  void initState() {
    super.initState();
    _resolveCache();
  }

  @override
  void didUpdateWidget(covariant CategoryThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _cachedFile = null;
      _loadedUrl = '';
      _resolveCache();
    }
  }

  Future<void> _resolveCache() async {
    final targetUrl = widget.imageUrl.trim();
    if (targetUrl.isEmpty) return;
    final file = await _loadCachedNetworkImage(targetUrl);
    if (!mounted) return;
    if (widget.imageUrl.trim() == targetUrl && file != null) {
      setState(() {
        _cachedFile = file;
        _loadedUrl = targetUrl;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final iconFallback = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: CustomerTheme.softPeach,
        borderRadius: BorderRadius.circular(widget.borderRadius),
      ),
      child: Icon(
        CategoryIconHelper.iconFor(widget.categoryName),
        size: widget.size * 0.65,
        color: CustomerTheme.primaryOrange,
      ),
    );

    if (widget.imageUrl.trim().isEmpty) {
      return iconFallback;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: (_cachedFile != null && _loadedUrl == widget.imageUrl.trim())
            ? Image.file(
                _cachedFile!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => iconFallback,
              )
            : Image.network(
                widget.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => iconFallback,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : iconFallback,
              ),
      ),
    );
  }
}

class EmptyStateWidget extends StatelessWidget {
  const EmptyStateWidget({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: CustomerTheme.softPeach,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(icon, size: 34, color: CustomerTheme.primaryOrange),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: CustomerTheme.charcoal,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: CustomerTheme.secondaryText, fontSize: 13),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class QuantitySelector extends StatelessWidget {
  const QuantitySelector({
    super.key,
    required this.quantity,
    required this.onDecrement,
    required this.onIncrement,
  });

  final int quantity;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: CustomerTheme.softPeach,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CustomerTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.remove, size: 18, color: CustomerTheme.deepNavy),
            onPressed: onDecrement,
          ),
          Text(
            '$quantity',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add, size: 18, color: CustomerTheme.primaryOrange),
            onPressed: onIncrement,
          ),
        ],
      ),
    );
  }
}

class FoodProductCard extends StatelessWidget {
  const FoodProductCard({
    super.key,
    required this.product,
    required this.imageUrl,
    required this.isFavourite,
    required this.cartQuantity,
    required this.onTap,
    required this.onToggleFavourite,
    required this.onAdd,
  });

  final CustomerProduct product;
  final String imageUrl;
  final bool isFavourite;
  final int cartQuantity;
  final VoidCallback onTap;
  final VoidCallback onToggleFavourite;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Stack(
                  children: [
                    FoodImage(
                      productName: product.name,
                      imageUrl: imageUrl,
                      width: 94,
                      height: 82,
                      borderRadius: 12,
                    ),
                    if (product.offerActive)
                      Positioned(
                        top: 5,
                        left: 5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: CustomerTheme.primaryOrange,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${product.discountPercentage}% OFF',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              product.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: CustomerTheme.charcoal,
                              ),
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: onToggleFavourite,
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Icon(
                                isFavourite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                color: isFavourite
                                    ? CustomerTheme.errorRed
                                    : CustomerTheme.secondaryText,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        product.categoryName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: CustomerTheme.secondaryText),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (product.offerActive)
                                  Text(
                                    LkrHelper.format(product.originalPriceCents),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: CustomerTheme.secondaryText,
                                      decoration: TextDecoration.lineThrough,
                                      fontSize: 11,
                                    ),
                                  ),
                                Text(
                                  LkrHelper.format(product.effectivePriceCents),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: CustomerTheme.primaryOrange,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (!product.isAvailable)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: CustomerTheme.errorRed.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: const Text(
                                'Unavailable',
                                style: TextStyle(
                                  color: CustomerTheme.errorRed,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            )
                          else
                            ElevatedButton.icon(
                              onPressed: onAdd,
                              icon: const Icon(Icons.shopping_cart_outlined, size: 15),
                              label: Text(
                                cartQuantity > 0 ? 'In Cart ($cartQuantity)' : 'Add to Cart',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: CustomerTheme.actionGreen,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class OrderStatusTimeline extends StatelessWidget {
  const OrderStatusTimeline({
    super.key,
    required this.status,
    this.statusHistory = const [],
  });

  final String status;
  final List<dynamic> statusHistory;

  static const List<Map<String, String>> _steps = [
    {'code': 'PENDING', 'label': 'Order Placed'},
    {'code': 'ACCEPTED', 'label': 'Order Accepted'},
    {'code': 'PREPARING', 'label': 'Preparing Food'},
    {'code': 'READY_FOR_PICKUP', 'label': 'Ready for Pickup'},
    {'code': 'PICKED_UP', 'label': 'Picked Up'},
    {'code': 'OUT_FOR_DELIVERY', 'label': 'Out for Delivery'},
    {'code': 'DELIVERED', 'label': 'Delivered'},
  ];

  String _timestampFor(String code) {
    for (final h in statusHistory) {
      if (h is Map && h['new_status'] == code && h['created_at'] != null) {
        final raw = h['created_at'].toString();
        if (raw.length >= 16) return raw.substring(0, 16).replaceAll('T', ' ');
        return raw;
      }
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    if (status == 'CANCELLED' || status == 'REJECTED') {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: CustomerTheme.errorRed.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.cancel_outlined, color: CustomerTheme.errorRed),
            const SizedBox(width: 8),
            Text(
              'Order $status',
              style: const TextStyle(color: CustomerTheme.errorRed, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );
    }

    int currentIdx = _steps.indexWhere((s) => s['code'] == status);
    if (currentIdx < 0) currentIdx = 0;

    return Column(
      children: [
        for (int i = 0; i < _steps.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Icon(
                  i <= currentIdx ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                  size: 20,
                  color: i <= currentIdx ? CustomerTheme.successGreen : Colors.grey.shade400,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _steps[i]['label']!,
                    style: TextStyle(
                      fontWeight: i == currentIdx ? FontWeight.w700 : FontWeight.w500,
                      color: i <= currentIdx ? CustomerTheme.charcoal : CustomerTheme.secondaryText,
                    ),
                  ),
                ),
                if (_timestampFor(_steps[i]['code']!).isNotEmpty)
                  Text(
                    _timestampFor(_steps[i]['code']!),
                    style: const TextStyle(fontSize: 11, color: CustomerTheme.secondaryText),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
