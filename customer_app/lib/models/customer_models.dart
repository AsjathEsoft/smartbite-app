class LkrHelper {
  LkrHelper._();

  static String format(int cents) {
    final abs = cents.abs();
    final rupees = abs ~/ 100;
    final rem = (abs % 100).toString().padLeft(2, '0');
    final prefix = cents < 0 ? '-Rs. ' : 'Rs. ';
    return '$prefix$rupees.$rem';
  }
}

class CustomerCategory {
  const CustomerCategory({
    required this.id,
    required this.name,
    required this.description,
    this.imageRef,
  });

  final String id;
  final String name;
  final String description;
  final String? imageRef;

  factory CustomerCategory.fromJson(Map<String, dynamic> json) {
    final rawImg = json['image_ref']?.toString().trim();
    return CustomerCategory(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      imageRef: (rawImg != null && rawImg.isNotEmpty) ? rawImg : null,
    );
  }
}

class CustomerProduct {
  const CustomerProduct({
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

  /// Effective selling price in LKR minor units (cents).
  final int priceCents;

  /// Original undiscounted price in LKR minor units (cents).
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

  factory CustomerProduct.fromJson(Map<String, dynamic> json) {
    final orig = (json['original_price_cents'] as num?)?.toInt() ??
        (json['price_cents'] as num?)?.toInt() ??
        0;
    final eff = (json['effective_price_cents'] as num?)?.toInt() ?? orig;
    final rawImg = json['image_ref']?.toString().trim();
    final rawStart = json['offer_start_date']?.toString().trim();
    final rawEnd = json['offer_end_date']?.toString().trim();
    final activeFlag = json['offer_active'] == true || json['offer_active'] == 1;
    final pct = (json['discount_percentage'] as num?)?.toInt() ?? 0;
    final discAmt = (json['discount_amount_cents'] as num?)?.toInt() ??
        (activeFlag && orig > eff ? orig - eff : 0);

    return CustomerProduct(
      id: (json['id'] ?? '').toString(),
      categoryId: (json['category_id'] ?? '').toString(),
      categoryName: (json['category_name'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      priceCents: eff,
      originalPriceCents: orig,
      imageRef: (rawImg != null && rawImg.isNotEmpty) ? rawImg : null,
      isAvailable: json['is_available'] == true || json['is_available'] == 1,
      discountEnabled: json['discount_enabled'] == true || json['discount_enabled'] == 1,
      discountPercentage: pct,
      offerStartDate: (rawStart != null && rawStart.isNotEmpty) ? rawStart : null,
      offerEndDate: (rawEnd != null && rawEnd.isNotEmpty) ? rawEnd : null,
      offerActive: activeFlag && pct > 0 && eff < orig,
      discountAmountCents: discAmt,
      effectivePriceCents: eff,
    );
  }
}

class CustomerAddress {
  const CustomerAddress({
    required this.id,
    required this.recipientName,
    required this.contactNumber,
    required this.streetAddress,
    required this.city,
    required this.deliveryInstructions,
    required this.isDefault,
  });

  final String id;
  final String recipientName;
  final String contactNumber;
  final String streetAddress;
  final String city;
  final String deliveryInstructions;
  final bool isDefault;

  String get formatted => '$streetAddress, $city';

  factory CustomerAddress.fromJson(Map<String, dynamic> json) {
    return CustomerAddress(
      id: (json['id'] ?? '').toString(),
      recipientName: (json['recipient_name'] ?? '').toString(),
      contactNumber: (json['contact_number'] ?? '').toString(),
      streetAddress: (json['street_address'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      deliveryInstructions: (json['delivery_instructions'] ?? '').toString(),
      isDefault: json['is_default'] == true,
    );
  }
}

class CartItemModel {
  const CartItemModel({
    required this.productId,
    required this.productName,
    required this.unitPriceCents,
    int? originalPriceCents,
    this.discountPercentage = 0,
    this.imageRef,
    required this.quantity,
    this.isAvailable = true,
  }) : originalPriceCents = originalPriceCents ?? unitPriceCents;

  final String productId;
  final String productName;
  final int unitPriceCents;
  final int originalPriceCents;
  final int discountPercentage;
  final String? imageRef;
  final int quantity;
  final bool isAvailable;

  bool get offerActive => discountPercentage > 0 && originalPriceCents > unitPriceCents;
  int get lineTotalCents => unitPriceCents * quantity;
  int get originalLineTotalCents => originalPriceCents * quantity;
  int get savingsCents =>
      offerActive ? (originalPriceCents - unitPriceCents) * quantity : 0;

  factory CartItemModel.fromJson(Map<String, dynamic> json) {
    final unit = ((json['unit_price_cents'] ??
                json['effective_price_cents'] ??
                json['price_cents']) as num?)
            ?.toInt() ??
        0;
    final orig = (json['original_price_cents'] as num?)?.toInt() ?? unit;
    final pct = (json['discount_percentage'] as num?)?.toInt() ?? 0;
    final rawImg = json['image_ref']?.toString().trim();
    return CartItemModel(
      productId: (json['product_id'] ?? '').toString(),
      productName: (json['product_name'] ?? '').toString(),
      unitPriceCents: unit,
      originalPriceCents: orig,
      discountPercentage: pct,
      imageRef: (rawImg != null && rawImg.isNotEmpty) ? rawImg : null,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      isAvailable: json['is_available'] != false,
    );
  }
}
