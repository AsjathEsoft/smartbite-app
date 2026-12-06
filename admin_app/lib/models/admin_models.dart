class LkrHelper {
  LkrHelper._();

  static String format(int cents) {
    final abs = cents.abs();
    final rupees = abs ~/ 100;
    final rem = (abs % 100).toString().padLeft(2, '0');
    final prefix = cents < 0 ? '-Rs. ' : 'Rs. ';
    return '$prefix$rupees.$rem';
  }

  static int parseToCents(String input) {
    final val = double.tryParse(input.replaceAll(',', '').trim());
    if (val == null || val <= 0) return -1;
    return (val * 100).round();
  }

  /// Matches backend PriceCalculator integer minor-unit rounding.
  static int calculateDiscountAmount(int originalCents, int discountPercent) {
    if (originalCents <= 0 || discountPercent <= 0) return 0;
    final clamped = discountPercent.clamp(0, 100);
    return (originalCents * clamped + 50) ~/ 100;
  }

  static int calculateFinalPrice(int originalCents, int discountPercent) {
    final disc = calculateDiscountAmount(originalCents, discountPercent);
    final result = originalCents - disc;
    return result < 0 ? 0 : result;
  }
}

class AdminCategory {
  const AdminCategory({
    required this.id,
    required this.name,
    required this.description,
    this.imageRef,
    required this.isActive,
  });

  final String id;
  final String name;
  final String description;
  final String? imageRef;
  final bool isActive;

  factory AdminCategory.fromJson(Map<String, dynamic> json) {
    final rawImg = json['image_ref']?.toString().trim();
    return AdminCategory(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      imageRef: (rawImg != null && rawImg.isNotEmpty) ? rawImg : null,
      isActive: json['is_active'] == true,
    );
  }
}

class AdminProduct {
  const AdminProduct({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.name,
    required this.description,
    required this.priceCents,
    required this.originalPriceCents,
    this.imageRef,
    required this.isAvailable,
    this.discountEnabled = false,
    this.discountPercentage = 0,
    this.offerStartDate,
    this.offerEndDate,
    this.offerActive = false,
    this.discountAmountCents = 0,
    required this.effectivePriceCents,
  });

  final String id;
  final String categoryId;
  final String categoryName;
  final String name;
  final String description;
  final int priceCents;
  final int originalPriceCents;
  final String? imageRef;
  final bool isAvailable;
  final bool discountEnabled;
  final int discountPercentage;
  final String? offerStartDate;
  final String? offerEndDate;
  final bool offerActive;
  final int discountAmountCents;
  final int effectivePriceCents;

  factory AdminProduct.fromJson(Map<String, dynamic> json) {
    final orig = (json['original_price_cents'] as num?)?.toInt() ??
        (json['price_cents'] as num?)?.toInt() ??
        0;
    final eff = (json['effective_price_cents'] as num?)?.toInt() ?? orig;
    final rawImg = json['image_ref']?.toString().trim();
    final rawStart = json['offer_start_date']?.toString().trim();
    final rawEnd = json['offer_end_date']?.toString().trim();
    return AdminProduct(
      id: (json['id'] ?? '').toString(),
      categoryId: (json['category_id'] ?? '').toString(),
      categoryName: (json['category_name'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      priceCents: orig,
      originalPriceCents: orig,
      imageRef: (rawImg != null && rawImg.isNotEmpty) ? rawImg : null,
      isAvailable: json['is_available'] == true,
      discountEnabled: json['discount_enabled'] == true,
      discountPercentage: (json['discount_percentage'] as num?)?.toInt() ?? 0,
      offerStartDate: (rawStart != null && rawStart.isNotEmpty) ? rawStart : null,
      offerEndDate: (rawEnd != null && rawEnd.isNotEmpty) ? rawEnd : null,
      offerActive: json['offer_active'] == true,
      discountAmountCents: (json['discount_amount_cents'] as num?)?.toInt() ?? 0,
      effectivePriceCents: eff,
    );
  }
}

class AdminUserItem {
  const AdminUserItem({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.role,
    required this.isActive,
    required this.isAvailable,
  });

  final String id;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String role;
  final bool isActive;
  final bool isAvailable;

  factory AdminUserItem.fromJson(Map<String, dynamic> json) {
    return AdminUserItem(
      id: (json['id'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phoneNumber: (json['phone_number'] ?? '').toString(),
      role: (json['role'] ?? '').toString(),
      isActive: json['is_active'] == true,
      isAvailable: json['is_available'] == true,
    );
  }
}
