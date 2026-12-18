package com.smartbite.repository;

import com.smartbite.util.PriceCalculator;
import com.smartbite.util.PriceCalculator.PriceInfo;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
public class CustomerDataRepository {

    private final JdbcTemplate jdbc;

    public CustomerDataRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    // --- Addresses ---
    public List<Map<String, Object>> findAddressesByCustomer(String customerId) {
        return jdbc.query(
                "SELECT * FROM addresses WHERE customer_id = ? ORDER BY is_default DESC, updated_at DESC",
                (rs, rowNum) -> mapAddress(rs),
                customerId
        );
    }

    public Optional<Map<String, Object>> findAddressByIdAndCustomer(String id, String customerId) {
        List<Map<String, Object>> list = jdbc.query(
                "SELECT * FROM addresses WHERE id = ? AND customer_id = ?",
                (rs, rowNum) -> mapAddress(rs),
                id, customerId
        );
        return list.isEmpty() ? Optional.empty() : Optional.of(list.get(0));
    }

    public void clearDefaultAddress(String customerId) {
        jdbc.update("UPDATE addresses SET is_default = 0 WHERE customer_id = ?", customerId);
    }

    public void insertAddress(
            String id, String customerId, String recipientName, String contactNumber,
            String streetAddress, String city, String instructions, boolean isDefault, String now
    ) {
        jdbc.update(
                "INSERT INTO addresses (id, customer_id, recipient_name, contact_number, street_address, city, "
                        + "delivery_instructions, is_default, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                id, customerId, recipientName, contactNumber, streetAddress, city, instructions, isDefault ? 1 : 0, now, now
        );
    }

    public void updateAddress(
            String id, String customerId, String recipientName, String contactNumber,
            String streetAddress, String city, String instructions, boolean isDefault, String now
    ) {
        jdbc.update(
                "UPDATE addresses SET recipient_name = ?, contact_number = ?, street_address = ?, city = ?, "
                        + "delivery_instructions = ?, is_default = ?, updated_at = ? WHERE id = ? AND customer_id = ?",
                recipientName, contactNumber, streetAddress, city, instructions, isDefault ? 1 : 0, now, id, customerId
        );
    }

    public void deleteAddress(String id, String customerId) {
        jdbc.update("DELETE FROM addresses WHERE id = ? AND customer_id = ?", id, customerId);
    }

    // --- Favourites ---
    public List<Map<String, Object>> findFavouritesByCustomer(String customerId) {
        return jdbc.query(
                "SELECT f.id AS favourite_id, f.created_at AS favourited_at, p.*, c.name AS category_name "
                        + "FROM favourites f "
                        + "JOIN products p ON p.id = f.product_id "
                        + "JOIN categories c ON c.id = p.category_id "
                        + "WHERE f.customer_id = ? ORDER BY f.created_at DESC",
                (rs, rowNum) -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("favourite_id", rs.getString("favourite_id"));
                    m.put("product_id", rs.getString("id"));
                    m.put("category_id", rs.getString("category_id"));
                    m.put("category_name", rs.getString("category_name"));
                    m.put("name", rs.getString("name"));
                    m.put("description", rs.getString("description"));
                    m.put("image_ref", rs.getString("image_ref"));
                    m.put("is_available", rs.getInt("is_available") == 1);
                    m.put("favourited_at", rs.getString("favourited_at"));
                    PriceInfo favPrice = PriceCalculator.calculate(
                            rs.getLong("price_cents"),
                            rs.getInt("discount_enabled") == 1,
                            rs.getInt("discount_percentage"),
                            rs.getString("offer_start_date"),
                            rs.getString("offer_end_date")
                    );
                    PriceCalculator.attachPricingFields(m, favPrice);
                    return m;
                },
                customerId
        );
    }

    public void addFavourite(String id, String customerId, String productId, String now) {
        jdbc.update(
                "INSERT INTO favourites (id, customer_id, product_id, created_at) VALUES (?, ?, ?, ?) ON CONFLICT (customer_id, product_id) DO NOTHING",
                id, customerId, productId, now
        );
    }

    public void removeFavourite(String customerId, String productId) {
        jdbc.update("DELETE FROM favourites WHERE customer_id = ? AND product_id = ?", customerId, productId);
    }

    // --- Cart Items ---
    public List<Map<String, Object>> findCartByCustomer(String customerId) {
        return jdbc.query(
                "SELECT ci.id, ci.product_id, ci.quantity, ci.updated_at, "
                        + "p.name AS product_name, p.price_cents, p.image_ref, p.is_available, "
                        + "p.discount_enabled, p.discount_percentage, p.offer_start_date, p.offer_end_date "
                        + "FROM cart_items ci JOIN products p ON p.id = ci.product_id "
                        + "WHERE ci.customer_id = ? ORDER BY ci.created_at ASC",
                (rs, rowNum) -> {
                    PriceInfo info = PriceCalculator.calculate(
                            rs.getLong("price_cents"),
                            rs.getInt("discount_enabled") == 1,
                            rs.getInt("discount_percentage"),
                            rs.getString("offer_start_date"),
                            rs.getString("offer_end_date")
                    );
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", rs.getString("id"));
                    m.put("product_id", rs.getString("product_id"));
                    m.put("product_name", rs.getString("product_name"));
                    m.put("original_price_cents", info.originalPriceCents());
                    m.put("discount_percentage", info.discountPercentage());
                    m.put("discount_amount_cents", info.discountAmountCents());
                    m.put("offer_active", info.offerActive());
                    m.put("price_cents", info.effectivePriceCents());
                    m.put("unit_price_cents", info.effectivePriceCents());
                    m.put("image_ref", rs.getString("image_ref"));
                    m.put("is_available", rs.getInt("is_available") == 1);
                    m.put("quantity", rs.getInt("quantity"));
                    m.put("updated_at", rs.getString("updated_at"));
                    return m;
                },
                customerId
        );
    }

    public void upsertCartItem(String id, String customerId, String productId, int quantity, String now) {
        jdbc.update(
                "INSERT INTO cart_items (id, customer_id, product_id, quantity, created_at, updated_at) "
                        + "VALUES (?, ?, ?, ?, ?, ?) "
                        + "ON CONFLICT(customer_id, product_id) DO UPDATE SET quantity = excluded.quantity, updated_at = excluded.updated_at",
                id, customerId, productId, quantity, now, now
        );
    }

    public void deleteCartItem(String customerId, String productId) {
        jdbc.update("DELETE FROM cart_items WHERE customer_id = ? AND product_id = ?", customerId, productId);
    }

    public void clearCart(String customerId) {
        jdbc.update("DELETE FROM cart_items WHERE customer_id = ?", customerId);
    }

    private Map<String, Object> mapAddress(java.sql.ResultSet rs) throws java.sql.SQLException {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", rs.getString("id"));
        m.put("customer_id", rs.getString("customer_id"));
        m.put("recipient_name", rs.getString("recipient_name"));
        m.put("contact_number", rs.getString("contact_number"));
        m.put("street_address", rs.getString("street_address"));
        m.put("city", rs.getString("city"));
        m.put("delivery_instructions", rs.getString("delivery_instructions"));
        m.put("is_default", rs.getInt("is_default") == 1);
        m.put("created_at", rs.getString("created_at"));
        m.put("updated_at", rs.getString("updated_at"));
        return m;
    }
}
