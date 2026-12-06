import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../models/admin_models.dart';
import '../providers/admin_data_provider.dart';
import '../theme/app_theme.dart';

class CategoryFormScreen extends StatefulWidget {
  const CategoryFormScreen({super.key, this.existing});

  final AdminCategory? existing;

  @override
  State<CategoryFormScreen> createState() => _CategoryFormScreenState();
}

class _CategoryFormScreenState extends State<CategoryFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  bool _active = true;

  File? _pickedFile;
  bool _removeExistingImage = false;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _descCtrl = TextEditingController(text: widget.existing?.description ?? '');
    _active = widget.existing?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final data = context.read<AdminDataProvider>();
    String? uploadedImageRef;

    if (_pickedFile != null) {
      uploadedImageRef = await data.uploadImage(_pickedFile!, type: 'category');
      if (uploadedImageRef == null) {
        if (!mounted) return;
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data.error ?? 'Failed to upload category image.'),
            backgroundColor: AdminTheme.errorRed,
          ),
        );
        return;
      }
    }

    final body = <String, dynamic>{
      'name': _nameCtrl.text.trim(),
      'description': _descCtrl.text.trim(),
      'is_active': _active,
    };

    if (uploadedImageRef != null) {
      body['image_ref'] = uploadedImageRef;
      body['remove_image'] = false;
    } else if (_removeExistingImage) {
      body['remove_image'] = true;
    }

    final ok = await data.saveCategory(id: widget.existing?.id, body: body);
    if (!mounted) return;
    setState(() => _saving = false);

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_isEditing ? 'Category updated.' : 'Category added.')),
      );
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(data.error ?? 'Could not save category.'),
          backgroundColor: AdminTheme.errorRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AdminDataProvider>();
    final existingUrl = data.resolveImageUrl(widget.existing?.imageRef);
    final hasDisplayedImage =
        _pickedFile != null || (!_removeExistingImage && existingUrl != null);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Category' : 'Add Category'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Category Image',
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
                        height: 156,
                        color: const Color(0xFFEEF4FF),
                        child: _pickedFile != null
                            ? Image.file(_pickedFile!, fit: BoxFit.cover)
                            : (!_removeExistingImage && existingUrl != null)
                                ? Image.network(
                                    existingUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => _emptyPlaceholder(),
                                  )
                                : _emptyPlaceholder(),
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
                          ? 'New category image ready to upload.'
                          : _removeExistingImage
                              ? 'Category image will be removed when saved.'
                              : existingUrl != null
                                  ? 'Current category image will be preserved unless changed.'
                                  : 'Optional: pick a category thumbnail from gallery.',
                      style: const TextStyle(fontSize: 12, color: AdminTheme.secondaryText),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Category Details',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AdminTheme.adminAccent,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'Category Name *'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Category name is required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Description'),
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Active Category',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      value: _active,
                      onChanged: (v) => setState(() => _active = v),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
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
                      ? 'Saving Category...'
                      : (_isEditing ? 'Update Category' : 'Save Category'),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyPlaceholder() {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.add_photo_alternate_outlined, size: 40, color: AdminTheme.adminAccent),
        SizedBox(height: 6),
        Text(
          'No category image selected',
          style: TextStyle(color: AdminTheme.secondaryText, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
