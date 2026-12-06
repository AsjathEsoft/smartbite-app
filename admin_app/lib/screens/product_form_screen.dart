import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../models/admin_models.dart';
import '../providers/admin_data_provider.dart';
import '../theme/app_theme.dart';

class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.existing});

  final AdminProduct? existing;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _discountPctCtrl;

  String _categoryId = '';
  bool _available = true;
  bool _discountEnabled = false;
  String? _offerStartDate;
  String? _offerEndDate;

  File? _pickedFile;
  bool _removeExistingImage = false;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final categories = context.read<AdminDataProvider>().categories;

    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _descCtrl = TextEditingController(text: existing?.description ?? '');
    _priceCtrl = TextEditingController(
      text: existing != null ? (existing.originalPriceCents / 100.0).toStringAsFixed(2) : '',
    );
    _discountPctCtrl = TextEditingController(
      text: existing != null && existing.discountPercentage > 0
          ? existing.discountPercentage.toString()
          : '',
    );

    if (existing != null && categories.any((c) => c.id == existing.categoryId)) {
      _categoryId = existing.categoryId;
    } else if (categories.isNotEmpty) {
      _categoryId = categories.first.id;
    }

    _available = existing?.isAvailable ?? true;
    _discountEnabled = existing?.discountEnabled ?? false;
    _offerStartDate = existing?.offerStartDate;
    _offerEndDate = existing?.offerEndDate;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _discountPctCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 85,
      );
      if (picked == null) return;
      setState(() {
        _pickedFile = File(picked.path);
        _removeExistingImage = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick image: $e')),
      );
    }
  }

  void _removeImage() {
    setState(() {
      _pickedFile = null;
      _removeExistingImage = true;
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    DateTime initial = now;
    final currentText = isStart ? _offerStartDate : _offerEndDate;
    if (currentText != null) {
      final parsed = DateTime.tryParse(currentText);
      if (parsed != null) initial = parsed;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1, 1, 1),
      lastDate: DateTime(now.year + 5, 12, 31),
    );
    if (picked == null) return;
    final formatted =
        '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    setState(() {
      if (isStart) {
        _offerStartDate = formatted;
      } else {
        _offerEndDate = formatted;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_discountEnabled && _offerStartDate != null && _offerEndDate != null) {
      if (_offerEndDate!.compareTo(_offerStartDate!) < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Offer end date must be on or after the start date.'),
            backgroundColor: AdminTheme.errorRed,
          ),
        );
        return;
      }
    }

    setState(() => _saving = true);
    final data = context.read<AdminDataProvider>();
    String? uploadedImageRef;

    if (_pickedFile != null) {
      uploadedImageRef = await data.uploadImage(_pickedFile!, type: 'product');
      if (uploadedImageRef == null) {
        if (!mounted) return;
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data.error ?? 'Failed to upload product image.'),
            backgroundColor: AdminTheme.errorRed,
          ),
        );
        return;
      }
    }

    final discountPct = _discountEnabled
        ? (int.tryParse(_discountPctCtrl.text.trim()) ?? 0)
        : 0;

    final body = <String, dynamic>{
      'category_id': _categoryId,
      'name': _nameCtrl.text.trim(),
      'description': _descCtrl.text.trim(),
      'price_cents': LkrHelper.parseToCents(_priceCtrl.text),
      'is_available': _available,
      'discount_enabled': _discountEnabled,
      'discount_percentage': discountPct,
      'offer_start_date': _discountEnabled ? _offerStartDate : null,
      'offer_end_date': _discountEnabled ? _offerEndDate : null,
    };

    if (uploadedImageRef != null) {
      body['image_ref'] = uploadedImageRef;
      body['remove_image'] = false;
    } else if (_removeExistingImage) {
      body['remove_image'] = true;
    }

    final ok = await data.saveProduct(id: widget.existing?.id, body: body);
    if (!mounted) return;
    setState(() => _saving = false);

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_isEditing ? 'Product updated.' : 'Product added.')),
      );
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(data.error ?? 'Could not save product.'),
          backgroundColor: AdminTheme.errorRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AdminDataProvider>();
    final categories = data.categories;
    final existingUrl = data.resolveImageUrl(widget.existing?.imageRef);
    final hasDisplayedImage =
        _pickedFile != null || (!_removeExistingImage && existingUrl != null);

    final origCents = LkrHelper.parseToCents(_priceCtrl.text);
    final validOrig = origCents > 0 ? origCents : 0;
    final pct = int.tryParse(_discountPctCtrl.text.trim()) ?? 0;
    final clampedPct = pct.clamp(0, 100);
    final discountAmt = _discountEnabled
        ? LkrHelper.calculateDiscountAmount(validOrig, clampedPct)
        : 0;
    final finalPrice = _discountEnabled
        ? LkrHelper.calculateFinalPrice(validOrig, clampedPct)
        : validOrig;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Product' : 'Add Product'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            // --- 1. Product Image Card ---
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Product Image',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AdminTheme.adminAccent,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: double.infinity,
                        height: 168,
                        color: AdminTheme.softPeach,
                        child: _pickedFile != null
                            ? Image.file(_pickedFile!, fit: BoxFit.cover)
                            : (!_removeExistingImage && existingUrl != null)
                                ? Image.network(
                                    existingUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => _emptyImagePlaceholder(),
                                  )
                                : _emptyImagePlaceholder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: _saving ? null : _pickImage,
                            icon: Icon(
                              hasDisplayedImage
                                  ? Icons.photo_library_outlined
                                  : Icons.add_photo_alternate_outlined,
                            ),
                            label: Text(hasDisplayedImage ? 'Replace Image' : 'Choose Image'),
                          ),
                        ),
                        if (hasDisplayedImage) ...[
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: _saving ? null : _removeImage,
                            icon: const Icon(Icons.delete_outline, color: AdminTheme.errorRed),
                            label: const Text(
                              'Remove',
                              style: TextStyle(color: AdminTheme.errorRed),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _pickedFile != null
                          ? 'New image ready to upload when you save.'
                          : _removeExistingImage
                              ? 'Current image will be removed when you save.'
                              : existingUrl != null
                                  ? 'Existing image will be preserved unless replaced or removed.'
                                  : 'Optional: pick a JPG, PNG, or WEBP photo from gallery.',
                      style: const TextStyle(fontSize: 12, color: AdminTheme.secondaryText),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // --- 2. Product Details Card ---
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Product Details',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AdminTheme.adminAccent,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'Product Name *'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Product name is required' : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: categories.any((c) => c.id == _categoryId)
                          ? _categoryId
                          : (categories.isNotEmpty ? categories.first.id : null),
                      decoration: const InputDecoration(labelText: 'Category *'),
                      items: categories
                          .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _categoryId = v);
                      },
                      validator: (v) => (v == null || v.isEmpty) ? 'Select a category' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Original Price (LKR) *',
                        prefixText: 'Rs. ',
                      ),
                      onChanged: (_) => setState(() {}),
                      validator: (v) =>
                          LkrHelper.parseToCents(v ?? '') <= 0 ? 'Enter a valid price' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Description'),
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Available on Customer Menu',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      value: _available,
                      onChanged: (v) => setState(() => _available = v),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // --- 3. Product Offers & Discounts Card ---
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.local_offer_outlined,
                            color: AdminTheme.primaryOrange, size: 20),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Offer & Discount',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: AdminTheme.adminAccent,
                            ),
                          ),
                        ),
                        Switch(
                          value: _discountEnabled,
                          activeThumbColor: AdminTheme.primaryOrange,
                          onChanged: (v) => setState(() {
                            _discountEnabled = v;
                            if (v && _discountPctCtrl.text.trim().isEmpty) {
                              _discountPctCtrl.text = '10';
                            }
                          }),
                        ),
                      ],
                    ),
                    Text(
                      _discountEnabled
                          ? 'Apply a percentage discount. Final selling price is calculated automatically.'
                          : 'Turn on to set a percentage offer on this product.',
                      style: const TextStyle(fontSize: 12, color: AdminTheme.secondaryText),
                    ),
                    if (_discountEnabled) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _discountPctCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Discount Percentage (%) *',
                          hintText: 'e.g. 20',
                          suffixText: '% OFF',
                        ),
                        onChanged: (_) => setState(() {}),
                        validator: (v) {
                          if (!_discountEnabled) return null;
                          final n = int.tryParse((v ?? '').trim());
                          if (n == null || n < 1 || n > 100) {
                            return 'Enter a whole number between 1 and 100';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [10, 15, 20, 25, 30].map((val) {
                          final selected = clampedPct == val;
                          return ChoiceChip(
                            label: Text('$val%'),
                            selected: selected,
                            onSelected: (_) {
                              setState(() => _discountPctCtrl.text = '$val');
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AdminTheme.softPeach,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AdminTheme.primaryOrange.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          children: [
                            _priceRow('Original Price', LkrHelper.format(validOrig)),
                            const SizedBox(height: 4),
                            _priceRow(
                              'Discount ($clampedPct%)',
                              '- ${LkrHelper.format(discountAmt)}',
                              valueColor: AdminTheme.errorRed,
                            ),
                            const Divider(height: 14),
                            _priceRow(
                              'Final Selling Price',
                              LkrHelper.format(finalPrice),
                              bold: true,
                              valueColor: AdminTheme.successGreen,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _DateFieldTile(
                              label: 'Offer Start Date',
                              value: _offerStartDate,
                              placeholder: 'Optional',
                              onTap: () => _pickDate(isStart: true),
                              onClear: _offerStartDate == null
                                  ? null
                                  : () => setState(() => _offerStartDate = null),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _DateFieldTile(
                              label: 'Offer End Date',
                              value: _offerEndDate,
                              placeholder: 'Optional',
                              onTap: () => _pickDate(isStart: false),
                              onClear: _offerEndDate == null
                                  ? null
                                  : () => setState(() => _offerEndDate = null),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AdminTheme.primaryOrange,
                ),
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(
                  _saving
                      ? 'Saving Product...'
                      : (_isEditing ? 'Update Product' : 'Save Product'),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyImagePlaceholder() {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.add_photo_alternate_outlined, size: 42, color: AdminTheme.primaryOrange),
        SizedBox(height: 6),
        Text(
          'No product image selected',
          style: TextStyle(color: AdminTheme.secondaryText, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _priceRow(String label, String value, {bool bold = false, Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: bold ? 14 : 12,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            color: AdminTheme.charcoal,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: bold ? 16 : 13,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
            color: valueColor ?? AdminTheme.charcoal,
          ),
        ),
      ],
    );
  }
}

class _DateFieldTile extends StatelessWidget {
  const _DateFieldTile({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String? value;
  final String placeholder;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          suffixIcon: onClear != null
              ? IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: onClear,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                )
              : const Icon(Icons.calendar_today_outlined, size: 16),
        ),
        child: Text(
          value ?? placeholder,
          style: TextStyle(
            fontSize: 13,
            color: value != null ? AdminTheme.charcoal : AdminTheme.secondaryText,
          ),
        ),
      ),
    );
  }
}
