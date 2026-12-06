class LkrHelper {
  LkrHelper._();

  static String format(int cents) {
    final rupees = cents ~/ 100;
    final rem = (cents % 100).toString().padLeft(2, '0');
    return 'Rs. $rupees.$rem';
  }
}

class DeliveryAssignmentModel {
  const DeliveryAssignmentModel({
    required this.id,
    required this.orderId,
    required this.orderReference,
    required this.orderStatus,
    required this.assignmentStatus,
    required this.paymentStatus,
    required this.totalCents,
    required this.deliveryAddress,
    required this.deliveryArea,
    required this.customerName,
    required this.customerPhone,
    required this.customerInstructions,
    required this.assignedAt,
    this.completedAt,
  });

  final String id;
  final String orderId;
  final String orderReference;
  final String orderStatus;
  final String assignmentStatus;
  final String paymentStatus;
  final int totalCents;
  final String deliveryAddress;
  final String deliveryArea;
  final String customerName;
  final String customerPhone;
  final String customerInstructions;
  final String assignedAt;
  final String? completedAt;

  factory DeliveryAssignmentModel.fromJson(Map<String, dynamic> json) {
    final addr = (json['delivery_address_snapshot'] ?? '').toString();
    final area = (json['delivery_area'] ?? _extractArea(addr)).toString();
    return DeliveryAssignmentModel(
      id: (json['id'] ?? '').toString(),
      orderId: (json['order_id'] ?? '').toString(),
      orderReference: (json['order_reference'] ?? json['order_id'] ?? '').toString(),
      orderStatus: (json['order_status'] ?? 'PENDING').toString(),
      assignmentStatus: (json['assignment_status'] ?? 'ASSIGNED').toString(),
      paymentStatus: (json['payment_status'] ?? 'UNPAID').toString(),
      totalCents: (json['total_cents'] as num?)?.toInt() ?? 0,
      deliveryAddress: addr,
      deliveryArea: area,
      customerName: (json['customer_name'] ?? '').toString(),
      customerPhone: (json['customer_phone'] ?? '').toString(),
      customerInstructions: (json['customer_instructions'] ?? '').toString(),
      assignedAt: (json['assigned_at'] ?? '').toString(),
      completedAt: json['completed_at']?.toString(),
    );
  }

  static String _extractArea(String address) {
    final idx = address.indexOf('), ');
    if (idx >= 0 && idx + 3 < address.length) {
      return address.substring(idx + 3);
    }
    return address;
  }
}
