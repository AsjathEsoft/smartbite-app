package com.smartbite.repository;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
public class OrderRepository {

    private final JdbcTemplate jdbc;

    public OrderRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<Map<String, Object>> findOrderByCheckoutRequest(String customerId, String checkoutRequestId) {
        List<Map<String, Object>> list = jdbc.query(
                "SELECT o.*, u.full_name AS customer_name, u.phone_number AS customer_phone "
                        + "FROM orders o JOIN users u ON u.id = o.customer_id "
                        + "WHERE o.customer_id = ? AND o.checkout_request_id = ?",
                (rs, rowNum) -> mapOrderRow(rs),
                customerId, checkoutRequestId
        );
        return list.isEmpty() ? Optional.empty() : Optional.of(list.get(0));
    }

    public Optional<Map<String, Object>> findOrderById(String orderId) {
        List<Map<String, Object>> list = jdbc.query(
                "SELECT o.*, u.full_name AS customer_name, u.phone_number AS customer_phone "
                        + "FROM orders o JOIN users u ON u.id = o.customer_id WHERE o.id = ?",
                (rs, rowNum) -> mapOrderRow(rs),
                orderId
        );
        return list.isEmpty() ? Optional.empty() : Optional.of(list.get(0));
    }

    public List<Map<String, Object>> findOrdersByCustomer(String customerId) {
        return jdbc.query(
                "SELECT o.*, u.full_name AS customer_name, u.phone_number AS customer_phone "
                        + "FROM orders o JOIN users u ON u.id = o.customer_id "
                        + "WHERE o.customer_id = ? ORDER BY o.created_at DESC",
                (rs, rowNum) -> mapOrderRow(rs),
                customerId
        );
    }

    public List<Map<String, Object>> findAllOrders(String statusFilter) {
        if (statusFilter != null && !statusFilter.isBlank()) {
            return jdbc.query(
                    "SELECT o.*, u.full_name AS customer_name, u.phone_number AS customer_phone "
                            + "FROM orders o JOIN users u ON u.id = o.customer_id "
                            + "WHERE o.order_status = ? ORDER BY o.created_at DESC",
                    (rs, rowNum) -> mapOrderRow(rs),
                    statusFilter.trim().toUpperCase()
            );
        }
        return jdbc.query(
                "SELECT o.*, u.full_name AS customer_name, u.phone_number AS customer_phone "
                        + "FROM orders o JOIN users u ON u.id = o.customer_id ORDER BY o.created_at DESC",
                (rs, rowNum) -> mapOrderRow(rs)
        );
    }

    public void insertOrder(
            String id, String orderReference, String customerId, String addressSnapshot,
            long subtotalCents, long deliveryFeeCents, long totalCents,
            String instructions, String checkoutRequestId, String now
    ) {
        jdbc.update(
                "INSERT INTO orders (id, order_reference, customer_id, delivery_address_snapshot, "
                        + "subtotal_cents, delivery_fee_cents, total_cents, payment_method, payment_status, "
                        + "order_status, customer_instructions, checkout_request_id, created_at, updated_at) "
                        + "VALUES (?, ?, ?, ?, ?, ?, ?, 'CASH_ON_DELIVERY', 'UNPAID', 'PENDING', ?, ?, ?, ?)",
                id, orderReference, customerId, addressSnapshot,
                subtotalCents, deliveryFeeCents, totalCents,
                instructions, checkoutRequestId, now, now
        );
    }

    public void updateOrderStatus(String orderId, String newStatus, String now) {
        jdbc.update(
                "UPDATE orders SET order_status = ?, updated_at = ? WHERE id = ?",
                newStatus, now, orderId
        );
    }

    public void markOrderAndPaymentPaid(String orderId, String collectedByUserId, String now) {
        jdbc.update(
                "UPDATE orders SET payment_status = 'PAID', updated_at = ? WHERE id = ?",
                now, orderId
        );
        jdbc.update(
                "UPDATE payments SET payment_status = 'PAID', collected_by_user_id = ?, collected_at = ? "
                        + "WHERE order_id = ? AND payment_status = 'UNPAID'",
                collectedByUserId, now, orderId
        );
    }

    public void insertOrderItem(
            String id, String orderId, String productId, String productNameSnapshot,
            long originalUnitPriceCents, int discountPercentageApplied, long discountAmountCents,
            long unitPriceCentsSnapshot, int quantity, long lineTotalCents
    ) {
        jdbc.update(
                "INSERT INTO order_items (id, order_id, product_id, product_name_snapshot, "
                        + "original_unit_price_cents, discount_percentage_applied, discount_amount_cents, "
                        + "unit_price_cents_snapshot, quantity, line_total_cents) "
                        + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                id, orderId, productId, productNameSnapshot,
                originalUnitPriceCents, discountPercentageApplied, discountAmountCents,
                unitPriceCentsSnapshot, quantity, lineTotalCents
        );
    }

    public List<Map<String, Object>> findOrderItems(String orderId) {
        return jdbc.query(
                "SELECT * FROM order_items WHERE order_id = ?",
                (rs, rowNum) -> {
                    long unitPrice = rs.getLong("unit_price_cents_snapshot");
                    long origPrice = rs.getLong("original_unit_price_cents");
                    if (origPrice <= 0) origPrice = unitPrice;
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", rs.getString("id"));
                    m.put("order_id", rs.getString("order_id"));
                    m.put("product_id", rs.getString("product_id"));
                    m.put("product_name", rs.getString("product_name_snapshot"));
                    m.put("original_unit_price_cents", origPrice);
                    m.put("discount_percentage_applied", rs.getInt("discount_percentage_applied"));
                    m.put("discount_amount_cents", rs.getLong("discount_amount_cents"));
                    m.put("unit_price_cents", unitPrice);
                    m.put("quantity", rs.getInt("quantity"));
                    m.put("line_total_cents", rs.getLong("line_total_cents"));
                    return m;
                },
                orderId
        );
    }

    public void insertPayment(String id, String orderId, long amountCents) {
        jdbc.update(
                "INSERT INTO payments (id, order_id, payment_method, amount_cents, payment_status) VALUES (?, ?, 'CASH_ON_DELIVERY', ?, 'UNPAID')",
                id, orderId, amountCents
        );
    }

    public Optional<Map<String, Object>> findPaymentByOrderId(String orderId) {
        List<Map<String, Object>> list = jdbc.query(
                "SELECT * FROM payments WHERE order_id = ?",
                (rs, rowNum) -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", rs.getString("id"));
                    m.put("order_id", rs.getString("order_id"));
                    m.put("payment_method", rs.getString("payment_method"));
                    m.put("amount_cents", rs.getLong("amount_cents"));
                    m.put("payment_status", rs.getString("payment_status"));
                    m.put("collected_by_user_id", rs.getString("collected_by_user_id"));
                    m.put("collected_at", rs.getString("collected_at"));
                    return m;
                },
                orderId
        );
        return list.isEmpty() ? Optional.empty() : Optional.of(list.get(0));
    }

    public void insertStatusHistory(String id, String orderId, String previousStatus, String newStatus, String userId, String note, String now) {
        jdbc.update(
                "INSERT INTO order_status_history (id, order_id, previous_status, new_status, updated_by_user_id, note, created_at) "
                        + "VALUES (?, ?, ?, ?, ?, ?, ?)",
                id, orderId, previousStatus, newStatus, userId, note, now
        );
    }

    public List<Map<String, Object>> findStatusHistory(String orderId) {
        return jdbc.query(
                "SELECT h.*, u.full_name AS updated_by_name, u.role AS updated_by_role "
                        + "FROM order_status_history h JOIN users u ON u.id = h.updated_by_user_id "
                        + "WHERE h.order_id = ? ORDER BY h.created_at ASC",
                (rs, rowNum) -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", rs.getString("id"));
                    m.put("previous_status", rs.getString("previous_status"));
                    m.put("new_status", rs.getString("new_status"));
                    m.put("updated_by_name", rs.getString("updated_by_name"));
                    m.put("updated_by_role", rs.getString("updated_by_role"));
                    m.put("note", rs.getString("note"));
                    m.put("created_at", rs.getString("created_at"));
                    return m;
                },
                orderId
        );
    }

    // --- Delivery Assignments ---
    public Optional<Map<String, Object>> findActiveAssignmentForOrder(String orderId) {
        List<Map<String, Object>> list = jdbc.query(
                "SELECT da.*, u.full_name AS delivery_person_name, u.phone_number AS delivery_person_phone "
                        + "FROM delivery_assignments da JOIN users u ON u.id = da.delivery_person_id "
                        + "WHERE da.order_id = ? AND da.assignment_status IN ('ASSIGNED', 'ACCEPTED', 'PICKED_UP')",
                (rs, rowNum) -> mapAssignment(rs),
                orderId
        );
        return list.isEmpty() ? Optional.empty() : Optional.of(list.get(0));
    }

    public Optional<Map<String, Object>> findCompletedAssignmentForOrder(String orderId) {
        List<Map<String, Object>> list = jdbc.query(
                "SELECT da.*, u.full_name AS delivery_person_name, u.phone_number AS delivery_person_phone "
                        + "FROM delivery_assignments da JOIN users u ON u.id = da.delivery_person_id "
                        + "WHERE da.order_id = ? AND da.assignment_status = 'COMPLETED' "
                        + "ORDER BY da.completed_at DESC LIMIT 1",
                (rs, rowNum) -> mapAssignment(rs),
                orderId
        );
        return list.isEmpty() ? Optional.empty() : Optional.of(list.get(0));
    }

    public List<Map<String, Object>> findAssignmentsForDriver(String driverId) {
        return jdbc.query(
                "SELECT da.*, u.full_name AS delivery_person_name, u.phone_number AS delivery_person_phone "
                        + "FROM delivery_assignments da JOIN users u ON u.id = da.delivery_person_id "
                        + "WHERE da.delivery_person_id = ? ORDER BY da.assigned_at DESC",
                (rs, rowNum) -> mapAssignment(rs),
                driverId
        );
    }

    public long countActiveAssignmentsForDriver(String driverId) {
        Long count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM delivery_assignments WHERE delivery_person_id = ? AND assignment_status IN ('ASSIGNED', 'ACCEPTED', 'PICKED_UP')",
                Long.class,
                driverId
        );
        return count != null ? count : 0L;
    }

    public void insertAssignment(String id, String orderId, String driverId, String now) {
        jdbc.update(
                "INSERT INTO delivery_assignments (id, order_id, delivery_person_id, assignment_status, assigned_at) "
                        + "VALUES (?, ?, ?, 'ASSIGNED', ?)",
                id, orderId, driverId, now
        );
    }

    public void updateAssignmentStatus(String assignmentId, String status, String timestampColumn, String now) {
        if (timestampColumn != null) {
            jdbc.update(
                    "UPDATE delivery_assignments SET assignment_status = ?, " + timestampColumn + " = ? WHERE id = ?",
                    status, now, assignmentId
            );
        } else {
            jdbc.update(
                    "UPDATE delivery_assignments SET assignment_status = ? WHERE id = ?",
                    status, assignmentId
            );
        }
    }

    // --- Reviews ---
    public Optional<Map<String, Object>> findReviewByOrderId(String orderId) {
        List<Map<String, Object>> list = jdbc.query(
                "SELECT r.*, drv.full_name AS delivery_person_name "
                        + "FROM reviews r LEFT JOIN users drv ON drv.id = r.delivery_person_id "
                        + "WHERE r.order_id = ?",
                (rs, rowNum) -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", rs.getString("id"));
                    m.put("customer_id", rs.getString("customer_id"));
                    m.put("order_id", rs.getString("order_id"));
                    m.put("rating", rs.getInt("rating"));
                    m.put("comment", rs.getString("comment"));
                    Object dRating = rs.getObject("delivery_rating");
                    m.put("delivery_rating", dRating != null ? ((Number) dRating).intValue() : null);
                    m.put("delivery_comment", rs.getString("delivery_comment"));
                    m.put("delivery_person_id", rs.getString("delivery_person_id"));
                    m.put("delivery_person_name", rs.getString("delivery_person_name"));
                    m.put("created_at", rs.getString("created_at"));
                    m.put("updated_at", rs.getString("updated_at"));
                    return m;
                },
                orderId
        );
        return list.isEmpty() ? Optional.empty() : Optional.of(list.get(0));
    }

    public void upsertReview(
            String id, String customerId, String orderId, int rating, String comment,
            Integer deliveryRating, String deliveryComment, String deliveryPersonId, String now
    ) {
        jdbc.update(
                "INSERT INTO reviews (id, customer_id, order_id, rating, comment, delivery_rating, delivery_comment, delivery_person_id, created_at, updated_at) "
                        + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?) "
                        + "ON CONFLICT(order_id) DO UPDATE SET "
                        + "rating = excluded.rating, comment = excluded.comment, "
                        + "delivery_rating = excluded.delivery_rating, delivery_comment = excluded.delivery_comment, "
                        + "delivery_person_id = COALESCE(excluded.delivery_person_id, reviews.delivery_person_id), "
                        + "updated_at = excluded.updated_at",
                id, customerId, orderId, rating, comment, deliveryRating, deliveryComment, deliveryPersonId, now, now
        );
    }

    public long sumPaidRevenueCents() {
        Long sum = jdbc.queryForObject(
                "SELECT COALESCE(SUM(p.amount_cents), 0) FROM payments p "
                        + "JOIN orders o ON o.id = p.order_id "
                        + "WHERE p.payment_status = 'PAID' AND o.order_status NOT IN ('CANCELLED', 'REJECTED')",
                Long.class
        );
        return sum != null ? sum : 0L;
    }

    public long sumPaidRevenueSince(String isoPrefixOrSince) {
        Long sum = jdbc.queryForObject(
                "SELECT COALESCE(SUM(p.amount_cents), 0) FROM payments p "
                        + "JOIN orders o ON o.id = p.order_id "
                        + "WHERE p.payment_status = 'PAID' AND o.order_status NOT IN ('CANCELLED', 'REJECTED') "
                        + "AND p.collected_at >= ?",
                Long.class,
                isoPrefixOrSince
        );
        return sum != null ? sum : 0L;
    }

    public Optional<Map<String, Object>> findAssignmentById(String assignmentId) {
        List<Map<String, Object>> list = jdbc.query(
                "SELECT da.*, u.full_name AS delivery_person_name, u.phone_number AS delivery_person_phone "
                        + "FROM delivery_assignments da JOIN users u ON u.id = da.delivery_person_id "
                        + "WHERE da.id = ?",
                (rs, rowNum) -> mapAssignment(rs),
                assignmentId
        );
        return list.isEmpty() ? Optional.empty() : Optional.of(list.get(0));
    }

    public List<Map<String, Object>> findDriverAssignmentsEnriched(String driverId, boolean historyOnly) {
        String statusClause = historyOnly
                ? "da.assignment_status IN ('COMPLETED', 'DECLINED', 'CANCELLED')"
                : "da.assignment_status IN ('ASSIGNED', 'ACCEPTED', 'PICKED_UP')";
        return jdbc.query(
                "SELECT da.*, u.full_name AS delivery_person_name, u.phone_number AS delivery_person_phone, "
                        + "o.order_reference, o.order_status, o.payment_status, o.total_cents, "
                        + "o.delivery_address_snapshot, o.customer_instructions, o.created_at AS order_created_at, "
                        + "c.full_name AS customer_name, c.phone_number AS customer_phone, "
                        + "p.collected_at AS payment_collected_at "
                        + "FROM delivery_assignments da "
                        + "JOIN users u ON u.id = da.delivery_person_id "
                        + "JOIN orders o ON o.id = da.order_id "
                        + "JOIN users c ON c.id = o.customer_id "
                        + "LEFT JOIN payments p ON p.order_id = o.id "
                        + "WHERE da.delivery_person_id = ? AND " + statusClause + " "
                        + "ORDER BY da.assigned_at DESC",
                (rs, rowNum) -> {
                    Map<String, Object> m = mapAssignment(rs);
                    m.put("order_reference", rs.getString("order_reference"));
                    m.put("order_status", rs.getString("order_status"));
                    m.put("payment_status", rs.getString("payment_status"));
                    m.put("total_cents", rs.getLong("total_cents"));
                    m.put("delivery_address_snapshot", rs.getString("delivery_address_snapshot"));
                    m.put("customer_instructions", rs.getString("customer_instructions"));
                    m.put("order_created_at", rs.getString("order_created_at"));
                    m.put("payment_collected_at", rs.getString("payment_collected_at"));
                    if (!historyOnly) {
                        m.put("customer_name", rs.getString("customer_name"));
                        m.put("customer_phone", rs.getString("customer_phone"));
                    }
                    return m;
                },
                driverId
        );
    }

    public List<Map<String, Object>> findAllReviewsForAdmin() {
        return jdbc.query(
                "SELECT r.*, o.order_reference, u.full_name AS customer_name, drv.full_name AS delivery_person_name "
                        + "FROM reviews r "
                        + "JOIN orders o ON o.id = r.order_id "
                        + "JOIN users u ON u.id = r.customer_id "
                        + "LEFT JOIN users drv ON drv.id = r.delivery_person_id "
                        + "ORDER BY r.updated_at DESC",
                (rs, rowNum) -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", rs.getString("id"));
                    m.put("order_id", rs.getString("order_id"));
                    m.put("order_reference", rs.getString("order_reference"));
                    m.put("customer_id", rs.getString("customer_id"));
                    m.put("customer_name", rs.getString("customer_name"));
                    m.put("rating", rs.getInt("rating"));
                    m.put("comment", rs.getString("comment"));
                    Object dRating = rs.getObject("delivery_rating");
                    m.put("delivery_rating", dRating != null ? ((Number) dRating).intValue() : null);
                    m.put("delivery_comment", rs.getString("delivery_comment"));
                    m.put("delivery_person_id", rs.getString("delivery_person_id"));
                    m.put("delivery_person_name", rs.getString("delivery_person_name"));
                    m.put("created_at", rs.getString("created_at"));
                    m.put("updated_at", rs.getString("updated_at"));
                    return m;
                }
        );
    }

    public List<Map<String, Object>> findDeliveryFeedbackForDriver(String driverId) {
        return jdbc.query(
                "SELECT r.id, r.order_id, o.order_reference, r.delivery_rating, r.delivery_comment, r.created_at, r.updated_at, "
                        + "da.id AS assignment_id "
                        + "FROM reviews r "
                        + "JOIN orders o ON o.id = r.order_id "
                        + "LEFT JOIN delivery_assignments da ON da.order_id = r.order_id AND da.delivery_person_id = r.delivery_person_id AND da.assignment_status = 'COMPLETED' "
                        + "WHERE r.delivery_person_id = ? AND r.delivery_rating IS NOT NULL "
                        + "ORDER BY r.updated_at DESC",
                (rs, rowNum) -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", rs.getString("id"));
                    m.put("order_id", rs.getString("order_id"));
                    m.put("assignment_id", rs.getString("assignment_id"));
                    m.put("order_reference", rs.getString("order_reference"));
                    m.put("delivery_rating", rs.getInt("delivery_rating"));
                    m.put("delivery_comment", rs.getString("delivery_comment"));
                    m.put("created_at", rs.getString("created_at"));
                    m.put("updated_at", rs.getString("updated_at"));
                    return m;
                },
                driverId
        );
    }

    public List<Map<String, Object>> findDriverPerformanceSummary() {
        return jdbc.query(
                "SELECT u.id, u.full_name, u.is_active, u.is_available, "
                        + "SUM(CASE WHEN da.assignment_status = 'COMPLETED' THEN 1 ELSE 0 END) AS completed_deliveries, "
                        + "SUM(CASE WHEN da.assignment_status = 'DECLINED' THEN 1 ELSE 0 END) AS declined_deliveries, "
                        + "COALESCE(SUM(CASE WHEN p.payment_status = 'PAID' AND p.collected_by_user_id = u.id THEN p.amount_cents ELSE 0 END), 0) AS cash_collected_cents, "
                        + "(SELECT ROUND(AVG(r.delivery_rating), 2) FROM reviews r WHERE r.delivery_person_id = u.id AND r.delivery_rating IS NOT NULL) AS average_delivery_rating, "
                        + "(SELECT COUNT(*) FROM reviews r WHERE r.delivery_person_id = u.id AND r.delivery_rating IS NOT NULL) AS delivery_review_count "
                        + "FROM users u "
                        + "LEFT JOIN delivery_assignments da ON da.delivery_person_id = u.id "
                        + "LEFT JOIN payments p ON p.order_id = da.order_id AND da.assignment_status = 'COMPLETED' "
                        + "WHERE u.role = 'DELIVERY_PERSON' "
                        + "GROUP BY u.id, u.full_name, u.is_active, u.is_available "
                        + "ORDER BY completed_deliveries DESC, u.full_name ASC",
                (rs, rowNum) -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", rs.getString("id"));
                    m.put("full_name", rs.getString("full_name"));
                    m.put("is_active", rs.getInt("is_active") == 1);
                    m.put("is_available", rs.getInt("is_available") == 1);
                    m.put("completed_deliveries", rs.getLong("completed_deliveries"));
                    m.put("declined_deliveries", rs.getLong("declined_deliveries"));
                    m.put("cash_collected_cents", rs.getLong("cash_collected_cents"));
                    Object avgObj = rs.getObject("average_delivery_rating");
                    m.put("average_delivery_rating", avgObj != null ? ((Number) avgObj).doubleValue() : null);
                    m.put("delivery_review_count", rs.getLong("delivery_review_count"));
                    return m;
                }
        );
    }

    private Map<String, Object> mapOrderRow(ResultSet rs) throws SQLException {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", rs.getString("id"));
        m.put("order_reference", rs.getString("order_reference"));
        m.put("customer_id", rs.getString("customer_id"));
        m.put("customer_name", rs.getString("customer_name"));
        m.put("customer_phone", rs.getString("customer_phone"));
        m.put("delivery_address_snapshot", rs.getString("delivery_address_snapshot"));
        m.put("subtotal_cents", rs.getLong("subtotal_cents"));
        m.put("delivery_fee_cents", rs.getLong("delivery_fee_cents"));
        m.put("total_cents", rs.getLong("total_cents"));
        m.put("payment_method", rs.getString("payment_method"));
        m.put("payment_status", rs.getString("payment_status"));
        m.put("order_status", rs.getString("order_status"));
        m.put("customer_instructions", rs.getString("customer_instructions"));
        m.put("checkout_request_id", rs.getString("checkout_request_id"));
        m.put("created_at", rs.getString("created_at"));
        m.put("updated_at", rs.getString("updated_at"));
        return m;
    }

    private Map<String, Object> mapAssignment(ResultSet rs) throws SQLException {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", rs.getString("id"));
        m.put("order_id", rs.getString("order_id"));
        m.put("delivery_person_id", rs.getString("delivery_person_id"));
        m.put("delivery_person_name", rs.getString("delivery_person_name"));
        m.put("delivery_person_phone", rs.getString("delivery_person_phone"));
        m.put("assignment_status", rs.getString("assignment_status"));
        m.put("assigned_at", rs.getString("assigned_at"));
        m.put("accepted_at", rs.getString("accepted_at"));
        m.put("picked_up_at", rs.getString("picked_up_at"));
        m.put("completed_at", rs.getString("completed_at"));
        return m;
    }
}
