package com.smartbite.config;

import com.zaxxer.hikari.HikariConfig;
import com.zaxxer.hikari.HikariDataSource;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;
import javax.sql.DataSource;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.io.ClassPathResource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.EnableTransactionManagement;
import org.sqlite.SQLiteConfig;

@Configuration
@EnableTransactionManagement
public class DatabaseConfig {

    private static final Logger log = LoggerFactory.getLogger(DatabaseConfig.class);

    @Bean
    public DataSource dataSource(@Value("${app.db.path:./data/smartbite.db}") String dbPath) throws IOException {
        Path resolved = Paths.get(dbPath).toAbsolutePath().normalize();
        if (resolved.getParent() != null) {
            Files.createDirectories(resolved.getParent());
        }

        // Configure SQLite with foreign key enforcement, WAL mode, and busy timeout.
        SQLiteConfig sqliteConfig = new SQLiteConfig();
        sqliteConfig.enforceForeignKeys(true);
        sqliteConfig.setJournalMode(SQLiteConfig.JournalMode.WAL);
        sqliteConfig.setBusyTimeout(5000);
        sqliteConfig.setSynchronous(SQLiteConfig.SynchronousMode.NORMAL);

        HikariConfig hikari = new HikariConfig();
        hikari.setDriverClassName("org.sqlite.JDBC");
        hikari.setJdbcUrl("jdbc:sqlite:" + resolved);
        hikari.setDataSourceProperties(sqliteConfig.toProperties());
        hikari.setConnectionInitSql("PRAGMA foreign_keys = ON; PRAGMA busy_timeout = 5000;");
        hikari.setMaximumPoolSize(4);
        hikari.setPoolName("SmartBiteSQLitePool");

        HikariDataSource dataSource = new HikariDataSource(hikari);
        initializeSchema(dataSource);
        applySafeMigrations(dataSource);
        log.info("SmartBite SQLite database ready at {}", resolved);
        return dataSource;
    }

    @Bean
    public JdbcTemplate jdbcTemplate(DataSource dataSource) {
        return new JdbcTemplate(dataSource);
    }

    @Bean
    public PlatformTransactionManager transactionManager(DataSource dataSource) {
        return new DataSourceTransactionManager(dataSource);
    }

    private void initializeSchema(DataSource dataSource) throws IOException {
        ClassPathResource resource = new ClassPathResource("database/schema.sql");
        String sql = new String(resource.getInputStream().readAllBytes(), StandardCharsets.UTF_8);
        String[] statements = sql.split(";");

        try (Connection connection = dataSource.getConnection();
             Statement stmt = connection.createStatement()) {
            for (String raw : statements) {
                String trimmed = raw.trim();
                if (!trimmed.isEmpty()) {
                    stmt.execute(trimmed);
                }
            }
            stmt.execute(
                    "INSERT OR IGNORE INTO schema_migrations (version, description, applied_at) "
                            + "VALUES (1, 'Initial SmartBite SQLite schema', datetime('now'))"
            );
        } catch (Exception ex) {
            throw new IllegalStateException("Failed to initialize SmartBite SQLite schema", ex);
        }
    }

    /**
     * Safe additive migrations preserving all existing SmartBite records.
     */
    private void applySafeMigrations(DataSource dataSource) {
        try (Connection conn = dataSource.getConnection();
             Statement stmt = conn.createStatement()) {

            // 1. Product discount columns
            addColumnIfMissing(conn, stmt, "products", "discount_enabled", "INTEGER NOT NULL DEFAULT 0");
            addColumnIfMissing(conn, stmt, "products", "discount_percentage", "INTEGER NOT NULL DEFAULT 0");
            addColumnIfMissing(conn, stmt, "products", "offer_start_date", "TEXT");
            addColumnIfMissing(conn, stmt, "products", "offer_end_date", "TEXT");

            // 2. Order item discount snapshot columns
            addColumnIfMissing(conn, stmt, "order_items", "original_unit_price_cents", "INTEGER NOT NULL DEFAULT 0");
            addColumnIfMissing(conn, stmt, "order_items", "discount_percentage_applied", "INTEGER NOT NULL DEFAULT 0");
            addColumnIfMissing(conn, stmt, "order_items", "discount_amount_cents", "INTEGER NOT NULL DEFAULT 0");
            stmt.execute(
                    "UPDATE order_items SET original_unit_price_cents = unit_price_cents_snapshot "
                            + "WHERE original_unit_price_cents = 0"
            );

            // 3. Separate delivery rating & assigned rider on reviews
            addColumnIfMissing(conn, stmt, "reviews", "delivery_rating", "INTEGER");
            addColumnIfMissing(conn, stmt, "reviews", "delivery_comment", "TEXT");
            addColumnIfMissing(conn, stmt, "reviews", "delivery_person_id", "TEXT");

            // Backfill completed rider ID for historical reviews where missing
            stmt.execute(
                    "UPDATE reviews SET delivery_person_id = ("
                            + "SELECT da.delivery_person_id FROM delivery_assignments da "
                            + "WHERE da.order_id = reviews.order_id AND da.assignment_status = 'COMPLETED' "
                            + "ORDER BY da.completed_at DESC LIMIT 1"
                            + ") WHERE delivery_person_id IS NULL"
            );

            // 4. Backfill catalog image references for seeded products & categories where NULL
            backfillSeededCatalogImages(conn);

            stmt.execute(
                    "INSERT OR IGNORE INTO schema_migrations (version, description, applied_at) "
                            + "VALUES (2, 'Product discounts, order price snapshots, category/product images, delivery reviews', datetime('now'))"
            );
        } catch (Exception ex) {
            throw new IllegalStateException("Failed to apply SmartBite SQLite migrations", ex);
        }
    }

    private void addColumnIfMissing(
            Connection conn, Statement stmt, String table, String column, String definition
    ) throws Exception {
        Set<String> cols = new HashSet<>();
        try (ResultSet rs = stmt.executeQuery("PRAGMA table_info(" + table + ")")) {
            while (rs.next()) {
                cols.add(rs.getString("name").toLowerCase());
            }
        }
        if (!cols.contains(column.toLowerCase())) {
            stmt.execute("ALTER TABLE " + table + " ADD COLUMN " + column + " " + definition);
            log.info("Added column {}.{}", table, column);
        }
    }

    private void backfillSeededCatalogImages(Connection conn) throws Exception {
        Map<String, String> productImages = new LinkedHashMap<>();
        productImages.put("prod-1", "/api/v1/uploads/catalog/prod_1_chicken_burger.jpg");
        productImages.put("prod-2", "/api/v1/uploads/catalog/prod_2_crispy_chicken_burger.jpg");
        productImages.put("prod-3", "/api/v1/uploads/catalog/prod_3_cheese_burger.jpg");
        productImages.put("prod-4", "/api/v1/uploads/catalog/prod_4_chicken_pizza.jpg");
        productImages.put("prod-5", "/api/v1/uploads/catalog/prod_5_vegetable_pizza.jpg");
        productImages.put("prod-6", "/api/v1/uploads/catalog/prod_6_chicken_fried_rice.jpg");
        productImages.put("prod-7", "/api/v1/uploads/catalog/prod_7_seafood_fried_rice.jpg");
        productImages.put("prod-8", "/api/v1/uploads/catalog/prod_8_chicken_kottu.jpg");
        productImages.put("prod-9", "/api/v1/uploads/catalog/prod_9_cheese_kottu.jpg");
        productImages.put("prod-10", "/api/v1/uploads/catalog/prod_10_vegetable_noodles.jpg");
        productImages.put("prod-11", "/api/v1/uploads/catalog/prod_11_chicken_noodles.jpg");
        productImages.put("prod-12", "/api/v1/uploads/catalog/prod_12_french_fries.jpg");
        productImages.put("prod-13", "/api/v1/uploads/catalog/prod_13_chicken_rolls.jpg");
        productImages.put("prod-14", "/api/v1/uploads/catalog/prod_14_chocolate_cake.jpg");
        productImages.put("prod-15", "/api/v1/uploads/catalog/prod_15_vanilla_ice_cream.jpg");
        productImages.put("prod-16", "/api/v1/uploads/catalog/prod_16_mango_juice.jpg");
        productImages.put("prod-17", "/api/v1/uploads/catalog/prod_17_orange_juice.jpg");
        productImages.put("prod-18", "/api/v1/uploads/catalog/prod_18_watermelon_juice.jpg");
        productImages.put("prod-19", "/api/v1/uploads/catalog/prod_19_sparkling_cola.jpg");
        productImages.put("prod-20", "/api/v1/uploads/catalog/prod_20_ginger_beer.jpg");
        productImages.put("prod-21", "/api/v1/uploads/catalog/prod_21_iced_coffee.jpg");
        productImages.put("prod-22", "/api/v1/uploads/catalog/prod_22_ceylon_milk_tea.jpg");

        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE products SET image_ref = ? WHERE id = ? AND (image_ref IS NULL OR image_ref = '')")) {
            for (Map.Entry<String, String> entry : productImages.entrySet()) {
                ps.setString(1, entry.getValue());
                ps.setString(2, entry.getKey());
                ps.executeUpdate();
            }
        }

        Map<String, String> categoryImages = new LinkedHashMap<>();
        categoryImages.put("cat-burgers", "/api/v1/uploads/catalog/prod_3_cheese_burger.jpg");
        categoryImages.put("cat-pizza", "/api/v1/uploads/catalog/prod_4_chicken_pizza.jpg");
        categoryImages.put("cat-fried-rice", "/api/v1/uploads/catalog/prod_6_chicken_fried_rice.jpg");
        categoryImages.put("cat-kottu", "/api/v1/uploads/catalog/prod_9_cheese_kottu.jpg");
        categoryImages.put("cat-noodles", "/api/v1/uploads/catalog/prod_11_chicken_noodles.jpg");
        categoryImages.put("cat-snacks", "/api/v1/uploads/catalog/prod_12_french_fries.jpg");
        categoryImages.put("cat-desserts", "/api/v1/uploads/catalog/prod_14_chocolate_cake.jpg");
        categoryImages.put("cat-juice", "/api/v1/uploads/catalog/prod_16_mango_juice.jpg");
        categoryImages.put("cat-drinks", "/api/v1/uploads/catalog/prod_19_sparkling_cola.jpg");
        categoryImages.put("cat-tea-coffee", "/api/v1/uploads/catalog/prod_22_ceylon_milk_tea.jpg");

        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE categories SET image_ref = ? WHERE id = ? AND (image_ref IS NULL OR image_ref = '')")) {
            for (Map.Entry<String, String> entry : categoryImages.entrySet()) {
                ps.setString(1, entry.getValue());
                ps.setString(2, entry.getKey());
                ps.executeUpdate();
            }
        }
    }
}
