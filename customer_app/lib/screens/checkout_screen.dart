import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/customer_models.dart';
import '../providers/customer_data_provider.dart';
import '../theme/app_theme.dart';
import 'addresses_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  String? _selectedAddressId;
  final _noteCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final addresses = context.read<CustomerDataProvider>().addresses;
    if (addresses.isNotEmpty) {
      final def = addresses.where((a) => a.isDefault).toList();
      _selectedAddressId = def.isNotEmpty ? def.first.id : addresses.first.id;
    }
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _placeOrder() async {
    if (_selectedAddressId == null || _selectedAddressId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add and select a delivery address.'),
        ),
      );
      return;
    }
    final data = context.read<CustomerDataProvider>();
    var confirmedUpdatedPrice = false;
    if (data.needsPriceConfirmation) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Product prices have changed'),
          content: Text(
            'Please review your updated total of '
            '${LkrHelper.format(data.cartSubtotalCents + data.deliveryFeeCents)}. '
            'Place the order at this total?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Confirm total'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      confirmedUpdatedPrice = true;
    }
    setState(() => _submitting = true);
    final checkoutRequestId = await data.getOrCreateCheckoutRequestId();
    final created = await data.placeOrder(
      addressId: _selectedAddressId!,
      checkoutRequestId: checkoutRequestId,
      instructions: _noteCtrl.text.trim(),
      confirmPriceChanges: confirmedUpdatedPrice,
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (created != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Order ${created['order_reference']} placed!'),
          backgroundColor: CustomerTheme.successGreen,
        ),
      );
      Navigator.of(context).pop(true);
    } else if (data.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(data.error!),
          backgroundColor: CustomerTheme.errorRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<CustomerDataProvider>();
    final addresses = data.addresses;
    if (_selectedAddressId == null && addresses.isNotEmpty) {
      _selectedAddressId = addresses.first.id;
    }
    final subtotal = data.cartSubtotalCents;
    final savings = data.cartTotalSavingsCents;
    final fee = data.deliveryFeeCents;
    final total = subtotal + fee;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Delivery Address',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              TextButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AddressesScreen()),
                  );
                },
                icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
                label: const Text('Manage'),
              ),
            ],
          ),
          if (addresses.isEmpty)
            Card(
              child: ListTile(
                title: const Text('No delivery address saved'),
                subtitle: const Text('Tap Manage to add your address first.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AddressesScreen()),
                  );
                },
              ),
            )
          else
            for (final a in addresses)
              Card(
                child: RadioListTile<String>(
                  value: a.id,
                  groupValue: _selectedAddressId,
                  onChanged: (v) => setState(() => _selectedAddressId = v),
                  title: Text(
                    a.recipientName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('${a.formatted} • ${a.contactNumber}'),
                ),
              ),
          const SizedBox(height: 14),
          const Text(
            'Payment Method',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Card(
            child: ListTile(
              leading: Icon(
                Icons.payments_outlined,
                color: CustomerTheme.successGreen,
              ),
              title: Text('Cash on Delivery (COD)'),
              subtitle: Text(
                'Pay in LKR when your rider arrives at your door.',
              ),
            ),
          ),
          if (data.needsPriceConfirmation)
            const Card(
              color: Color(0xFFFFF4E5),
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Product prices have changed. Review the updated total before placing your order.',
                ),
              ),
            ),
          const SizedBox(height: 14),
          TextField(
            controller: _noteCtrl,
            decoration: const InputDecoration(
              labelText: 'Delivery / Kitchen Instructions (optional)',
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Items Subtotal'),
                      Text(LkrHelper.format(subtotal)),
                    ],
                  ),
                  if (savings > 0) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Offer Savings',
                          style: TextStyle(
                            color: CustomerTheme.successGreen,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '- ${LkrHelper.format(savings)}',
                          style: const TextStyle(
                            color: CustomerTheme.successGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Delivery Fee'),
                      Text(LkrHelper.format(fee)),
                    ],
                  ),
                  const Divider(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Payable',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        LkrHelper.format(total),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: CustomerTheme.primaryOrange,
                          fontSize: 17,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: CustomerTheme.primaryOrange,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _submitting || addresses.isEmpty ? null : _placeOrder,
            child: _submitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    data.needsPriceConfirmation
                        ? 'Review Updated Total • ${LkrHelper.format(total)}'
                        : 'Place Order • ${LkrHelper.format(total)}',
                  ),
          ),
        ),
      ),
    );
  }
}
