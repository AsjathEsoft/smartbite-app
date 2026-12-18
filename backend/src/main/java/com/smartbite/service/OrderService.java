package com.smartbite.service;

import com.smartbite.dto.SmartBiteDtos.OrderItemInput;
import com.smartbite.dto.SmartBiteDtos.PlaceOrderRequest;
import com.smartbite.dto.SmartBiteDtos.ReviewRequest;
import com.smartbite.exception.ApiException;
import com.smartbite.model.UserAccount;
import com.smartbite.repository.CatalogRepository;
import com.smartbite.repository.CustomerDataRepository;
import com.smartbite.repository.OrderRepository;
import com.smartbite.repository.UserRepository;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class OrderService {

    private final OrderRepository orderRepo;
    private final CatalogRepository catalogRepo;
    private final CustomerDataRepository customerRepo;
    private final UserRepository userRepo;
    private final long deliveryFeeCents;

    public OrderService(
            OrderRepository orderRepo,
            CatalogRepository catalogRepo,
            CustomerDataRepository customerRepo,
            UserRepository userRepo,
            @Value("${app.delivery-fee-cents:25000}") long deliveryFeeCents
    ) {
        this.orderRepo = orderRepo;
        this.catalogRepo = catalogRepo;
        this.customerRepo = customerRepo;
        this.userRepo = userRepo;
        this.deliveryFeeCents = deliveryFeeCents;
    }

    public long getDeliveryFeeCents() {
        return deliveryFeeCents;
    }

    @Transactional
    public Map<String, Object> placeOrder(String customerId, PlaceOrderRequest req) {
        // 1. Idempotency check using checkout_request_id
        Optional<Map<String, Object>> existingOpt = orderRepo.findOrderByCheckoutRequest(customerId, req.checkoutRequestId().trim());
        if (existingOpt.isPresent()) {
            Map<String, Object> existing = existingOpt.get();
            String existingId = String.valueOf(existing.get("id"));
            List<Map<String, Object>> existingItems = orderRepo.findOrderItems(existingId);
            if (existingItems.size() != req.items().size()) {
                throw ApiException.conflict("CHECKOUT_CONFLICT", "Checkout request ID was already used for a different order.");
            }
            return buildOrderDetail(existing);
        }

        // 2. Verify delivery address belongs to customer
        Map<String, Object> address = customerRepo.findAddressByIdAndCustomer(req.addressId(), customerId)
                .orElseThrow(() -> ApiException.validation("Selected delivery address was not found."));

        String addressSnapshot = address.get("recipient_name") + " (" + address.get("contact_number") + "), "
                + address.get("street_address") + ", " + address.get("city");
        if (address.get("delivery_instructions") != null && !String.valueOf(address.get("delivery_instructions")).isBlank()) {
            addressSnapshot += " — Note: " + address.get("delivery_instructions");
        }

        // 3. Validate products, availability, and server prices
        long subtotalCents = 0L;
        boolean priceChanged = false;
        List<Map<String, Object>> preparedItems = new ArrayList<>();

        for (OrderItemInput input : req.items()) {
            Map<String, Object> product = catalogRepo.findProductById(input.productId())
                    .orElseThrow(() -> ApiException.validation("A selected product no longer exists."));
            if (!Boolean.TRUE.equals(product.get("is_available"))) {
                throw ApiException.validation(product.get("name") + " is currently unavailable.");
            }
            long originalPrice = ((Number) product.get("original_price_cents")).longValue();
            long effectivePrice = ((Number) product.get("effective_price_cents")).longValue();
            boolean offerActive = Boolean.TRUE.equals(product.get("offer_active"));
            int appliedPct = offerActive ? ((Number) product.get("discount_percentage")).intValue() : 0;
            long discountAmt = offerActive ? ((Number) product.get("discount_amount_cents")).longValue() : 0L;

            if (input.expectedUnitPriceCents() != null && input.expectedUnitPriceCents() != effectivePrice) {
                priceChanged = true;
            }
            long lineTotal = effectivePrice * input.quantity();
            subtotalCents += lineTotal;

            Map<String, Object> row = new LinkedHashMap<>();
            row.put("product_id", product.get("id"));
            row.put("product_name", product.get("name"));
            row.put("original_unit_price_cents", originalPrice);
            row.put("discount_percentage_applied", appliedPct);
            row.put("discount_amount_cents", discountAmt);
            row.put("unit_price_cents", effectivePrice);
            row.put("quantity", input.quantity());
            row.put("line_total_cents", lineTotal);
            preparedItems.add(row);
        }

        if (priceChanged) {
            String message = Boolean.TRUE.equals(req.confirmPriceChanges())
                    ? "Product prices changed again. Please review the updated cart before confirming."
                    : "Product prices have changed. Please review the updated cart and confirm the new total.";
            throw ApiException.conflict("PRICE_CHANGED", message);
        }

        long totalCents = subtotalCents + deliveryFeeCents;
        String now = Instant.now().toString();
        String orderId = "ord-" + UUID.randomUUID().toString().substring(0, 8);
        String orderRef = "SB-" + (System.currentTimeMillis() % 1000000);

        orderRepo.insertOrder(
                orderId, orderRef, customerId, addressSnapshot,
                subtotalCents, deliveryFeeCents, totalCents,
                req.customerInstructions() != null ? req.customerInstructions().trim() : null,
                req.checkoutRequestId().trim(),
                now
        );

        for (Map<String, Object> item : preparedItems) {
            orderRepo.insertOrderItem(
                    UUID.randomUUID().toString(),
                    orderId,
                    String.valueOf(item.get("product_id")),
                    String.valueOf(item.get("product_name")),
                    ((Number) item.get("original_unit_price_cents")).longValue(),
                    ((Number) item.get("discount_percentage_applied")).intValue(),
                    ((Number) item.get("discount_amount_cents")).longValue(),
                    ((Number) item.get("unit_price_cents")).longValue(),
                    ((Number) item.get("quantity")).intValue(),
                    ((Number) item.get("line_total_cents")).longValue()
            );
        }

        orderRepo.insertPayment(UUID.randomUUID().toString(), orderId, totalCents);
        orderRepo.insertStatusHistory(UUID.randomUUID().toString(), orderId, null, "PENDING", customerId, "Order placed (Cash on Delivery)", now);
        customerRepo.clearCart(customerId);

        return getOrderForCustomer(customerId, orderId);
    }

    public List<Map<String, Object>> listOrdersForCustomer(String customerId) {
        return orderRepo.findOrdersByCustomer(customerId);
    }

    public Map<String, Object> getOrderForCustomer(String customerId, String orderId) {
        Map<String, Object> order = orderRepo.findOrderById(orderId)
                .filter(o -> customerId.equals(o.get("customer_id")))
                .orElseThrow(() -> ApiException.notFound("Order not found."));
        return buildOrderDetail(order);
    }

    @Transactional
    public Map<String, Object> cancelOrderByCustomer(String customerId, String orderId, String note) {
        Map<String, Object> order = orderRepo.findOrderById(orderId)
                .filter(o -> customerId.equals(o.get("customer_id")))
                .orElseThrow(() -> ApiException.notFound("Order not found."));
        String currentStatus = String.valueOf(order.get("order_status"));
        if (!"PENDING".equals(currentStatus)) {
            throw ApiException.conflict("INVALID_STATUS", "Only PENDING orders can be cancelled.");
        }
        String now = Instant.now().toString();
        orderRepo.updateOrderStatus(orderId, "CANCELLED", now);
        orderRepo.insertStatusHistory(
                UUID.randomUUID().toString(), orderId, currentStatus, "CANCELLED",
                customerId, note != null ? note : "Cancelled by customer", now
        );
        return getOrderForCustomer(customerId, orderId);
    }

    @Transactional
    public Map<String, Object> upsertReview(String customerId, String orderId, ReviewRequest req) {
        Map<String, Object> order = orderRepo.findOrderById(orderId)
                .filter(o -> customerId.equals(o.get("customer_id")))
                .orElseThrow(() -> ApiException.notFound("Order not found."));
        if (!"DELIVERED".equals(order.get("order_status"))) {
            throw ApiException.validation("Reviews can only be submitted after the order is delivered.");
        }
        String completedRiderId = orderRepo.findCompletedAssignmentForOrder(orderId)
                .map(a -> String.valueOf(a.get("delivery_person_id")))
                .orElse(null);

        String now = Instant.now().toString();
        String foodComment = (req.comment() != null && !req.comment().isBlank()) ? req.comment().trim() : null;
        String deliveryComment = (req.deliveryComment() != null && !req.deliveryComment().isBlank())
                ? req.deliveryComment().trim()
                : null;
        orderRepo.upsertReview(
                UUID.randomUUID().toString(),
                customerId,
                orderId,
                req.rating(),
                foodComment,
                req.deliveryRating(),
                deliveryComment,
                completedRiderId,
                now
        );
        return orderRepo.findReviewByOrderId(orderId).orElseThrow();
    }

    public Map<String, Object> getDeliveryFeedbackForDriver(String driverId) {
        List<Map<String, Object>> feedback = orderRepo.findDeliveryFeedbackForDriver(driverId);
        long sum = 0L;
        for (Map<String, Object> row : feedback) {
            sum += ((Number) row.get("delivery_rating")).longValue();
        }
        Double avg = feedback.isEmpty() ? null : Math.round((sum * 100.0) / feedback.size()) / 100.0;
        Map<String, Object> summary = new LinkedHashMap<>();
        summary.put("average_delivery_rating", avg);
        summary.put("total_delivery_reviews", feedback.size());

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("summary", summary);
        result.put("data", feedback);
        return result;
    }

    // --- Admin Order Management ---
    public List<Map<String, Object>> listAllOrdersForAdmin(String statusFilter) {
        return orderRepo.findAllOrders(statusFilter);
    }

    public Map<String, Object> getOrderForAdmin(String orderId) {
        Map<String, Object> order = orderRepo.findOrderById(orderId)
                .orElseThrow(() -> ApiException.notFound("Order not found."));
        return buildOrderDetail(order);
    }

    @Transactional
    public Map<String, Object> updateOrderStatusByAdmin(String adminId, String orderId, String expectedFrom, String targetStatus, String note) {
        Map<String, Object> order = orderRepo.findOrderById(orderId)
                .orElseThrow(() -> ApiException.notFound("Order not found."));
        String current = String.valueOf(order.get("order_status"));
        if (!expectedFrom.equals(current)) {
            throw ApiException.conflict("INVALID_TRANSITION", "Order must be " + expectedFrom + " to transition to " + targetStatus + ".");
        }
        String now = Instant.now().toString();
        orderRepo.updateOrderStatus(orderId, targetStatus, now);
        orderRepo.insertStatusHistory(UUID.randomUUID().toString(), orderId, current, targetStatus, adminId, note, now);
        return getOrderForAdmin(orderId);
    }

    @Transactional
    public Map<String, Object> assignDeliveryPerson(String adminId, String orderId, String driverId) {
        Map<String, Object> order = orderRepo.findOrderById(orderId)
                .orElseThrow(() -> ApiException.notFound("Order not found."));
        String status = String.valueOf(order.get("order_status"));
        if (!"ACCEPTED".equals(status) && !"PREPARING".equals(status) && !"READY_FOR_PICKUP".equals(status)) {
            throw ApiException.conflict("INVALID_ORDER_STATE", "Order is not eligible for delivery assignment.");
        }
        if (orderRepo.findActiveAssignmentForOrder(orderId).isPresent()) {
            throw ApiException.conflict("ALREADY_ASSIGNED", "This order already has an active delivery assignment.");
        }

        UserAccount driver = userRepo.findById(driverId)
                .filter(u -> "DELIVERY_PERSON".equals(u.getRole()))
                .orElseThrow(() -> ApiException.notFound("Delivery person not found."));
        if (!driver.isActive() || !driver.isAvailable()) {
            throw ApiException.conflict("DRIVER_UNAVAILABLE", "Selected delivery person is inactive or unavailable.");
        }

        String now = Instant.now().toString();
        orderRepo.insertAssignment(UUID.randomUUID().toString(), orderId, driver.getId(), now);
        orderRepo.insertStatusHistory(
                UUID.randomUUID().toString(), orderId, status, status,
                adminId, "Assigned to delivery person: " + driver.getFullName(), now
        );
        return getOrderForAdmin(orderId);
    }

    // --- Delivery Person Workflow (Phase 07) ---
    public Map<String, Object> getDeliveryDashboard(String driverId) {
        UserAccount driver = userRepo.findById(driverId)
                .filter(u -> "DELIVERY_PERSON".equals(u.getRole()))
                .orElseThrow(() -> ApiException.notFound("Delivery person not found."));

        List<Map<String, Object>> activeList = orderRepo.findDriverAssignmentsEnriched(driverId, false);
        List<Map<String, Object>> historyList = orderRepo.findDriverAssignmentsEnriched(driverId, true);

        int pendingAssignments = 0;
        int activeDeliveries = 0;
        for (Map<String, Object> row : activeList) {
            String st = String.valueOf(row.get("assignment_status"));
            if ("ASSIGNED".equals(st)) {
                pendingAssignments++;
            } else if ("ACCEPTED".equals(st) || "PICKED_UP".equals(st)) {
                activeDeliveries++;
            }
        }

        String colomboTodayPrefix = LocalDate.now(ZoneId.of("Asia/Colombo"))
                .atStartOfDay(ZoneId.of("Asia/Colombo"))
                .toInstant()
                .toString();

        int completedDeliveries = 0;
        int todaysCompleted = 0;
        long cashTodayCents = 0L;
        long totalCashCents = 0L;

        for (Map<String, Object> row : historyList) {
            if ("COMPLETED".equals(row.get("assignment_status"))) {
                completedDeliveries++;
                String completedAt = row.get("completed_at") != null ? String.valueOf(row.get("completed_at")) : "";
                if (!completedAt.isEmpty() && completedAt.compareTo(colomboTodayPrefix) >= 0) {
                    todaysCompleted++;
                }
                if ("PAID".equals(row.get("payment_status"))) {
                    long amount = ((Number) row.get("total_cents")).longValue();
                    totalCashCents += amount;
                    String collectedAt = row.get("payment_collected_at") != null
                            ? String.valueOf(row.get("payment_collected_at"))
                            : "";
                    if (!collectedAt.isEmpty() && collectedAt.compareTo(colomboTodayPrefix) >= 0) {
                        cashTodayCents += amount;
                    }
                }
            }
        }

        List<Map<String, Object>> feedback = orderRepo.findDeliveryFeedbackForDriver(driverId);
        int deliveryReviewCount = feedback.size();
        Double averageDeliveryRating = null;
        if (deliveryReviewCount > 0) {
            int ratingSum = 0;
            for (Map<String, Object> row : feedback) {
                ratingSum += ((Number) row.get("delivery_rating")).intValue();
            }
            averageDeliveryRating = Math.round((ratingSum * 100.0) / deliveryReviewCount) / 100.0;
        }

        Map<String, Object> dash = new LinkedHashMap<>();
        dash.put("driver_id", driver.getId());
        dash.put("driver_name", driver.getFullName());
        dash.put("is_available", driver.isAvailable());
        dash.put("pending_assignments", pendingAssignments);
        dash.put("active_deliveries", activeDeliveries);
        dash.put("completed_deliveries", completedDeliveries);
        dash.put("todays_completed_deliveries", todaysCompleted);
        dash.put("cash_collected_today_cents", cashTodayCents);
        dash.put("total_cash_collected_cents", totalCashCents);
        dash.put("average_delivery_rating", averageDeliveryRating);
        dash.put("delivery_review_count", deliveryReviewCount);
        dash.put("currency", "LKR");
        return dash;
    }

    @Transactional
    public Map<String, Object> updateDriverAvailability(String driverId, boolean available) {
        if (!available && orderRepo.countActiveAssignmentsForDriver(driverId) > 0) {
            throw ApiException.conflict(
                    "ACTIVE_DELIVERIES",
                    "You cannot go unavailable while you have pending or active deliveries."
            );
        }
        userRepo.updateAvailability(driverId, available, Instant.now().toString());
        return Map.of("is_available", available);
    }

    public List<Map<String, Object>> listAssignedOrdersForDriver(String driverId) {
        return orderRepo.findDriverAssignmentsEnriched(driverId, false);
    }

    public Map<String, Object> getAssignmentDetailForDriver(String driverId, String assignmentId) {
        Map<String, Object> assignment = requireOwnedAssignment(driverId, assignmentId);
        String orderId = String.valueOf(assignment.get("order_id"));
        Map<String, Object> order = orderRepo.findOrderById(orderId)
                .orElseThrow(() -> ApiException.notFound("Order not found."));

        Map<String, Object> detail = new LinkedHashMap<>(assignment);
        detail.put("order_reference", order.get("order_reference"));
        detail.put("order_status", order.get("order_status"));
        detail.put("payment_method", order.get("payment_method"));
        detail.put("payment_status", order.get("payment_status"));
        detail.put("subtotal_cents", order.get("subtotal_cents"));
        detail.put("delivery_fee_cents", order.get("delivery_fee_cents"));
        detail.put("total_cents", order.get("total_cents"));
        detail.put("delivery_address_snapshot", order.get("delivery_address_snapshot"));
        detail.put("customer_instructions", order.get("customer_instructions"));

        String assignStatus = String.valueOf(assignment.get("assignment_status"));
        if ("ASSIGNED".equals(assignStatus) || "ACCEPTED".equals(assignStatus) || "PICKED_UP".equals(assignStatus)) {
            detail.put("customer_name", order.get("customer_name"));
            detail.put("customer_phone", order.get("customer_phone"));
        }
        detail.put("items", orderRepo.findOrderItems(orderId));
        detail.put("status_history", orderRepo.findStatusHistory(orderId));
        detail.put("payment", orderRepo.findPaymentByOrderId(orderId).orElse(null));
        if ("COMPLETED".equals(assignStatus)) {
            Optional<Map<String, Object>> revOpt = orderRepo.findReviewByOrderId(orderId);
            if (revOpt.isPresent()) {
                Map<String, Object> rev = revOpt.get();
                if (driverId.equals(rev.get("delivery_person_id")) && rev.get("delivery_rating") != null) {
                    Map<String, Object> fb = new LinkedHashMap<>();
                    fb.put("delivery_rating", rev.get("delivery_rating"));
                    fb.put("delivery_comment", rev.get("delivery_comment"));
                    fb.put("created_at", rev.get("created_at"));
                    fb.put("updated_at", rev.get("updated_at"));
                    detail.put("delivery_feedback", fb);
                }
            }
        }
        return detail;
    }

    @Transactional
    public Map<String, Object> acceptAssignment(String driverId, String assignmentId) {
        Map<String, Object> assignment = requireOwnedAssignment(driverId, assignmentId);
        String status = String.valueOf(assignment.get("assignment_status"));
        if (!"ASSIGNED".equals(status)) {
            throw ApiException.conflict("INVALID_ASSIGNMENT_STATE", "Only ASSIGNED orders can be accepted.");
        }
        String now = Instant.now().toString();
        orderRepo.updateAssignmentStatus(assignmentId, "ACCEPTED", "accepted_at", now);
        String orderId = String.valueOf(assignment.get("order_id"));
        Map<String, Object> order = orderRepo.findOrderById(orderId).orElseThrow();
        String orderStatus = String.valueOf(order.get("order_status"));
        orderRepo.insertStatusHistory(
                UUID.randomUUID().toString(), orderId, orderStatus, orderStatus,
                driverId, "Delivery person accepted the assignment", now
        );
        return getAssignmentDetailForDriver(driverId, assignmentId);
    }

    @Transactional
    public Map<String, Object> declineAssignment(String driverId, String assignmentId, String reason) {
        Map<String, Object> assignment = requireOwnedAssignment(driverId, assignmentId);
        String status = String.valueOf(assignment.get("assignment_status"));
        if (!"ASSIGNED".equals(status)) {
            throw ApiException.conflict("INVALID_ASSIGNMENT_STATE", "Only pending ASSIGNED orders can be declined.");
        }
        String now = Instant.now().toString();
        orderRepo.updateAssignmentStatus(assignmentId, "DECLINED", null, now);
        String orderId = String.valueOf(assignment.get("order_id"));
        Map<String, Object> order = orderRepo.findOrderById(orderId).orElseThrow();
        String orderStatus = String.valueOf(order.get("order_status"));
        String note = (reason != null && !reason.isBlank())
                ? "Delivery declined: " + reason.trim()
                : "Delivery assignment declined by rider (available for reassignment)";
        orderRepo.insertStatusHistory(
                UUID.randomUUID().toString(), orderId, orderStatus, orderStatus,
                driverId, note, now
        );
        return getAssignmentDetailForDriver(driverId, assignmentId);
    }

    @Transactional
    public Map<String, Object> confirmPickup(String driverId, String assignmentId) {
        Map<String, Object> assignment = requireOwnedAssignment(driverId, assignmentId);
        if (!"ACCEPTED".equals(assignment.get("assignment_status"))) {
            throw ApiException.conflict("INVALID_ASSIGNMENT_STATE", "Assignment must be ACCEPTED before pickup.");
        }
        String orderId = String.valueOf(assignment.get("order_id"));
        Map<String, Object> order = orderRepo.findOrderById(orderId).orElseThrow();
        String orderStatus = String.valueOf(order.get("order_status"));
        if (!"READY_FOR_PICKUP".equals(orderStatus)) {
            throw ApiException.conflict("FOOD_NOT_READY", "Food cannot be picked up until status is READY_FOR_PICKUP.");
        }
        String now = Instant.now().toString();
        orderRepo.updateAssignmentStatus(assignmentId, "PICKED_UP", "picked_up_at", now);
        orderRepo.updateOrderStatus(orderId, "PICKED_UP", now);
        orderRepo.insertStatusHistory(
                UUID.randomUUID().toString(), orderId, orderStatus, "PICKED_UP",
                driverId, "Food collected from SmartBite kitchen", now
        );
        return getAssignmentDetailForDriver(driverId, assignmentId);
    }

    @Transactional
    public Map<String, Object> markOutForDelivery(String driverId, String assignmentId) {
        Map<String, Object> assignment = requireOwnedAssignment(driverId, assignmentId);
        if (!"PICKED_UP".equals(assignment.get("assignment_status"))) {
            throw ApiException.conflict("INVALID_ASSIGNMENT_STATE", "Confirm food pickup before marking Out for Delivery.");
        }
        String orderId = String.valueOf(assignment.get("order_id"));
        Map<String, Object> order = orderRepo.findOrderById(orderId).orElseThrow();
        String orderStatus = String.valueOf(order.get("order_status"));
        if (!"PICKED_UP".equals(orderStatus)) {
            throw ApiException.conflict("INVALID_ORDER_STATE", "Order must be PICKED_UP before OUT_FOR_DELIVERY.");
        }
        String now = Instant.now().toString();
        orderRepo.updateOrderStatus(orderId, "OUT_FOR_DELIVERY", now);
        orderRepo.insertStatusHistory(
                UUID.randomUUID().toString(), orderId, orderStatus, "OUT_FOR_DELIVERY",
                driverId, "Rider is on the way to the customer", now
        );
        return getAssignmentDetailForDriver(driverId, assignmentId);
    }

    @Transactional
    public Map<String, Object> collectCash(String driverId, String assignmentId) {
        Map<String, Object> assignment = requireOwnedAssignment(driverId, assignmentId);
        if (!"PICKED_UP".equals(assignment.get("assignment_status"))) {
            throw ApiException.conflict("INVALID_ASSIGNMENT_STATE", "Cash can only be collected after food pickup.");
        }
        String orderId = String.valueOf(assignment.get("order_id"));
        Map<String, Object> order = orderRepo.findOrderById(orderId).orElseThrow();
        String orderStatus = String.valueOf(order.get("order_status"));
        if (!"PICKED_UP".equals(orderStatus) && !"OUT_FOR_DELIVERY".equals(orderStatus)) {
            throw ApiException.conflict("INVALID_ORDER_STATE", "Order is not in an active delivery state for cash collection.");
        }
        if ("PAID".equals(order.get("payment_status"))) {
            throw ApiException.conflict("ALREADY_PAID", "Cash payment has already been collected for this order.");
        }
        String now = Instant.now().toString();
        orderRepo.markOrderAndPaymentPaid(orderId, driverId, now);
        orderRepo.insertStatusHistory(
                UUID.randomUUID().toString(), orderId, orderStatus, orderStatus,
                driverId, "Cash on Delivery collected by rider", now
        );
        return getAssignmentDetailForDriver(driverId, assignmentId);
    }

    @Transactional
    public Map<String, Object> completeDelivery(String driverId, String assignmentId, boolean confirmCashCollected) {
        Map<String, Object> assignment = requireOwnedAssignment(driverId, assignmentId);
        if (!"PICKED_UP".equals(assignment.get("assignment_status"))) {
            throw ApiException.conflict("INVALID_ASSIGNMENT_STATE", "Order must be picked up before completion.");
        }
        String orderId = String.valueOf(assignment.get("order_id"));
        Map<String, Object> order = orderRepo.findOrderById(orderId).orElseThrow();
        String orderStatus = String.valueOf(order.get("order_status"));
        if (!"OUT_FOR_DELIVERY".equals(orderStatus)) {
            throw ApiException.conflict("INVALID_ORDER_STATE", "Mark order OUT_FOR_DELIVERY before completing delivery.");
        }

        String paymentStatus = String.valueOf(order.get("payment_status"));
        if (!"PAID".equals(paymentStatus) && !confirmCashCollected) {
            throw ApiException.validation("Confirm Cash on Delivery collection before completing delivery.");
        }

        String now = Instant.now().toString();
        if (!"PAID".equals(paymentStatus) && confirmCashCollected) {
            orderRepo.markOrderAndPaymentPaid(orderId, driverId, now);
        }
        orderRepo.updateAssignmentStatus(assignmentId, "COMPLETED", "completed_at", now);
        orderRepo.updateOrderStatus(orderId, "DELIVERED", now);
        orderRepo.insertStatusHistory(
                UUID.randomUUID().toString(), orderId, orderStatus, "DELIVERED",
                driverId, "Order delivered and Cash on Delivery settled", now
        );
        return getAssignmentDetailForDriver(driverId, assignmentId);
    }

    public List<Map<String, Object>> listDeliveryHistoryForDriver(String driverId, String filter) {
        List<Map<String, Object>> all = orderRepo.findDriverAssignmentsEnriched(driverId, true);
        String f = filter != null ? filter.trim().toLowerCase() : "all";
        String todayPrefix = LocalDate.now(ZoneId.of("Asia/Colombo"))
                .atStartOfDay(ZoneId.of("Asia/Colombo"))
                .toInstant()
                .toString();

        List<Map<String, Object>> result = new ArrayList<>();
        for (Map<String, Object> row : all) {
            String assignStatus = String.valueOf(row.get("assignment_status"));
            String assignedAt = row.get("assigned_at") != null ? String.valueOf(row.get("assigned_at")) : "";
            String completedAt = row.get("completed_at") != null ? String.valueOf(row.get("completed_at")) : "";

            // Expose only delivery area (city/street suffix) without full customer phone/name in history.
            String rawAddr = row.get("delivery_address_snapshot") != null
                    ? String.valueOf(row.get("delivery_address_snapshot"))
                    : "";
            String area = rawAddr;
            int commaIdx = rawAddr.indexOf("), ");
            if (commaIdx >= 0 && commaIdx + 3 < rawAddr.length()) {
                area = rawAddr.substring(commaIdx + 3);
            }
            Map<String, Object> clean = new LinkedHashMap<>(row);
            clean.put("delivery_area", area);
            clean.remove("delivery_address_snapshot");

            boolean include = switch (f) {
                case "today" -> (!completedAt.isEmpty() && completedAt.compareTo(todayPrefix) >= 0)
                        || (!assignedAt.isEmpty() && assignedAt.compareTo(todayPrefix) >= 0);
                case "completed" -> "COMPLETED".equals(assignStatus);
                case "declined" -> "DECLINED".equals(assignStatus);
                case "cancelled" -> "CANCELLED".equals(assignStatus);
                default -> true;
            };
            if (include) {
                result.add(clean);
            }
        }
        return result;
    }

    private Map<String, Object> requireOwnedAssignment(String driverId, String assignmentId) {
        Map<String, Object> assignment = orderRepo.findAssignmentById(assignmentId)
                .orElseThrow(() -> ApiException.notFound("Delivery assignment not found."));
        if (!driverId.equals(assignment.get("delivery_person_id"))) {
            throw ApiException.forbidden("You are not authorized to access this delivery assignment.");
        }
        return assignment;
    }

    private Map<String, Object> buildOrderDetail(Map<String, Object> order) {
        String orderId = String.valueOf(order.get("id"));
        Map<String, Object> detail = new LinkedHashMap<>(order);
        detail.put("items", orderRepo.findOrderItems(orderId));
        detail.put("status_history", orderRepo.findStatusHistory(orderId));
        detail.put(
                "assignment",
                orderRepo.findActiveAssignmentForOrder(orderId)
                        .or(() -> orderRepo.findCompletedAssignmentForOrder(orderId))
                        .orElse(null)
        );
        detail.put("payment", orderRepo.findPaymentByOrderId(orderId).orElse(null));
        detail.put("review", orderRepo.findReviewByOrderId(orderId).orElse(null));
        return detail;
    }
}
