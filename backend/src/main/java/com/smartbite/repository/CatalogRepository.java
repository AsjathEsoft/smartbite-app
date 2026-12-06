package com.smartbite.repository;

import com.smartbite.util.PriceCalculator;
import com.smartbite.util.PriceCalculator.PriceInfo;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
public class CatalogRepository {

    private final JdbcTemplate jdbc;

    public CatalogRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public List<Map<String, Object>> findCategories(boolean activeOnly) {
        String sql = activeOnly
                ? "SELECT * FROM categories WHERE is_active = 1 ORDER BY name ASC"
                : "SELECT * FROM categories ORDER BY name ASC";
        return jdbc.query(sql, (rs, rowNum) -> mapCategory(rs));
    }

    public Optional<Map<String, Object>> findCategoryById(String id) {
        List<Map<String, Object>> list = jdbc.query(
                "SELECT * FROM categories WHERE id = ?",
                (rs, rowNum) -> mapCategory(rs),
                id
        );
        return list.isEmpty() ? Optional.empty() : Optional.of(list.get(0));
    }

    public void insertCategory(String id, String name, String description, String imageRef, boolean active, String createdAt) {
        jdbc.update(
                "INSERT INTO categories (id, name, description, image_ref, is_active, created_at) VALUES (?, ?, ?, ?, ?, ?)",
                id, name, description, imageRef, active ? 1 : 0, createdAt
        );
    }

    public void updateCategory(String id, String name, String description, String imageRef, boolean active) {
        jdbc.update(
                "UPDATE categories SET name = ?, description = ?, image_ref = ?, is_active = ? WHERE id = ?",
                name, description, imageRef, active ? 1 : 0, id
        );
    }

    public long countProductsInCategory(String categoryId) {
        Long count = jdbc.queryForObject("SELECT COUNT(*) FROM products WHERE category_id = ?", Long.class, categoryId);
        return count != null ? count : 0L;
    }

    public void deleteCategory(String id) {
        jdbc.update("DELETE FROM categories WHERE id = ?", id);
    }

    public List<Map<String, Object>> findProducts(boolean availableOnly) {
        String sql = availableOnly
                ? "SELECT p.*, c.name AS category_name FROM products p JOIN categories c ON c.id = p.category_id "
                        + "WHERE p.is_available = 1 AND c.is_active = 1 ORDER BY p.name ASC"
                : "SELECT p.*, c.name AS category_name FROM products p JOIN categories c ON c.id = p.category_id "
                        + "ORDER BY p.updated_at DESC";
        return jdbc.query(sql, (rs, rowNum) -> mapProduct(rs));
    }

    public Optional<Map<String, Object>> findProductById(String id) {
        List<Map<String, Object>> list = jdbc.query(
                "SELECT p.*, c.name AS category_name FROM products p JOIN categories c ON c.id = p.category_id WHERE p.id = ?",
                (rs, rowNum) -> mapProduct(rs),
                id
        );
        return list.isEmpty() ? Optional.empty() : Optional.of(list.get(0));
    }

    public void insertProduct(
            String id, String categoryId, String name, String description,
            long priceCents, String imageRef, boolean available,
            boolean discountEnabled, int discountPercentage, String offerStartDate, String offerEndDate,
            String now
    ) {
        jdbc.update(
                "INSERT INTO products (id, category_id, name, description, price_cents, image_ref, is_available, "
                        + "discount_enabled, discount_percentage, offer_start_date, offer_end_date, created_at, updated_at) "
                        + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                id, categoryId, name, description, priceCents, imageRef, available ? 1 : 0,
                discountEnabled ? 1 : 0, discountPercentage, offerStartDate, offerEndDate, now, now
        );
    }

    public void updateProduct(
            String id, String categoryId, String name, String description,
            long priceCents, String imageRef, boolean available,
            boolean discountEnabled, int discountPercentage, String offerStartDate, String offerEndDate,
            String now
    ) {
        jdbc.update(
                "UPDATE products SET category_id = ?, name = ?, description = ?, price_cents = ?, image_ref = ?, "
                        + "is_available = ?, discount_enabled = ?, discount_percentage = ?, "
                        + "offer_start_date = ?, offer_end_date = ?, updated_at = ? WHERE id = ?",
                categoryId, name, description, priceCents, imageRef, available ? 1 : 0,
                discountEnabled ? 1 : 0, discountPercentage, offerStartDate, offerEndDate, now, id
        );
    }

    public long countOrderReferencesForProduct(String productId) {
        Long count = jdbc.queryForObject("SELECT COUNT(*) FROM order_items WHERE product_id = ?", Long.class, productId);
        return count != null ? count : 0L;
    }

    public void deleteProduct(String id) {
        jdbc.update("DELETE FROM products WHERE id = ?", id);
    }

    private Map<String, Object> mapCategory(ResultSet rs) throws SQLException {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", rs.getString("id"));
        m.put("name", rs.getString("name"));
        m.put("description", rs.getString("description"));
        m.put("image_ref", rs.getString("image_ref"));
        m.put("is_active", rs.getInt("is_active") == 1);
        m.put("created_at", rs.getString("created_at"));
        return m;
    }

    private Map<String, Object> mapProduct(ResultSet rs) throws SQLException {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", rs.getString("id"));
        m.put("category_id", rs.getString("category_id"));
        m.put("category_name", rs.getString("category_name"));
        m.put("name", rs.getString("name"));
        m.put("description", rs.getString("description"));
        m.put("image_ref", rs.getString("image_ref"));
        m.put("is_available", rs.getInt("is_available") == 1);
        m.put("created_at", rs.getString("created_at"));
        m.put("updated_at", rs.getString("updated_at"));

        long originalCents = rs.getLong("price_cents");
        boolean discEnabled = rs.getInt("discount_enabled") == 1;
        int discPct = rs.getInt("discount_percentage");
        String start = rs.getString("offer_start_date");
        String end = rs.getString("offer_end_date");
        PriceInfo info = PriceCalculator.calculate(originalCents, discEnabled, discPct, start, end);
        PriceCalculator.attachPricingFields(m, info);
        return m;
    }
}
