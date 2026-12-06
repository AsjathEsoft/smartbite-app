import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/admin_models.dart';
import '../providers/admin_data_provider.dart';
import '../theme/app_theme.dart';
import 'category_form_screen.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  Future<void> _openCategoryForm(BuildContext context, {AdminCategory? existing}) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CategoryFormScreen(existing: existing),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AdminDataProvider>();
    return Scaffold(
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        itemCount: data.categories.length,
        itemBuilder: (context, idx) {
          final c = data.categories[idx];
          final imageUrl = data.resolveImageUrl(c.imageRef);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: ListTile(
                onTap: () => _openCategoryForm(context, existing: c),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                leading: _AdminCategoryThumbnail(
                  imageUrl: imageUrl,
                  isActive: c.isActive,
                ),
                title: Text(
                  c.name,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AdminTheme.charcoal),
                ),
                subtitle: Text(
                  '${c.description} • ${c.isActive ? 'Active' : 'Inactive'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AdminTheme.secondaryText),
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) async {
                    if (action == 'edit') {
                      await _openCategoryForm(context, existing: c);
                    } else if (action == 'delete') {
                      final ok = await data.deleteCategory(c.id);
                      if (!ok && context.mounted && data.error != null) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(data.error!)));
                      }
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'admin_category_fab',
        backgroundColor: AdminTheme.adminAccent,
        foregroundColor: Colors.white,
        onPressed: () => _openCategoryForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Category'),
      ),
    );
  }
}

class _AdminCategoryThumbnail extends StatelessWidget {
  const _AdminCategoryThumbnail({
    required this.imageUrl,
    required this.isActive,
  });

  final String? imageUrl;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    Widget fallback() {
      return Container(
        width: 48,
        height: 48,
        color: isActive ? const Color(0xFFEEF4FF) : const Color(0xFFF2F4F7),
        child: Icon(
          Icons.account_tree_outlined,
          color: isActive ? AdminTheme.adminAccent : AdminTheme.secondaryText,
          size: 22,
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 48,
        height: 48,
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
