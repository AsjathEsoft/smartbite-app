import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/delivery_auth_provider.dart';
import '../providers/delivery_data_provider.dart';
import '../theme/app_theme.dart';
import 'delivery_feedback_screen.dart';

class DeliveryProfileScreen extends StatelessWidget {
  const DeliveryProfileScreen({super.key});

  Future<void> _showEditProfileDialog(BuildContext context) async {
    final auth = context.read<DeliveryAuthProvider>();
    final nameCtrl = TextEditingController(
      text: (auth.user?['full_name'] ?? '').toString(),
    );
    final phoneCtrl = TextEditingController(
      text: (auth.user?['phone_number'] ?? '').toString(),
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Rider Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              decoration: const InputDecoration(labelText: 'Phone Number'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final ok = await auth.updateProfile(
                nameCtrl.text,
                phoneCtrl.text,
              );
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              if (ok && auth.profilePending) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Saved on this phone. Changes will sync when connected.',
                    ),
                  ),
                );
              } else if (!ok && auth.error != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(auth.error!),
                    backgroundColor: DeliveryTheme.errorRed,
                  ),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showChangePasswordDialog(BuildContext context) async {
    final auth = context.read<DeliveryAuthProvider>();
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentCtrl,
              decoration: const InputDecoration(labelText: 'Current Password'),
              obscureText: true,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: newCtrl,
              decoration: const InputDecoration(
                labelText: 'New Password (min 8 chars)',
              ),
              obscureText: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final ok = await auth.changePassword(
                currentCtrl.text,
                newCtrl.text,
              );
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok ? 'Password updated.' : (auth.error ?? 'Failed'),
                  ),
                ),
              );
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<DeliveryAuthProvider>();
    final data = context.watch<DeliveryDataProvider>();
    final user = auth.user;
    final avgRating = data.dashboard['average_delivery_rating'] as num?;
    final reviewCount =
        (data.dashboard['delivery_review_count'] as num?)?.toInt() ?? 0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: DeliveryTheme.lightGreen,
              child: Icon(
                Icons.delivery_dining,
                color: DeliveryTheme.primaryGreen,
              ),
            ),
            title: Text(
              (user?['full_name'] ?? 'Delivery Rider').toString(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              '${user?['email'] ?? ''}\n${user?['phone_number'] ?? ''}',
            ),
            isThreeLine: true,
            trailing: IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _showEditProfileDialog(context),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.star_rounded,
              color: DeliveryTheme.primaryOrange,
            ),
            title: const Text('Delivery Ratings & Feedback'),
            subtitle: Text(
              reviewCount > 0 && avgRating != null
                  ? '${avgRating.toStringAsFixed(1)} ★ ($reviewCount ${reviewCount == 1 ? 'review' : 'reviews'})'
                  : 'No ratings yet',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const DeliveryFeedbackScreen(),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Change Password'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showChangePasswordDialog(context),
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () => auth.logout(),
          icon: const Icon(Icons.logout, color: DeliveryTheme.errorRed),
          label: const Text(
            'Sign Out',
            style: TextStyle(color: DeliveryTheme.errorRed),
          ),
        ),
      ],
    );
  }
}
