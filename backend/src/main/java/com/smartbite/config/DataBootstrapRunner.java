package com.smartbite.config;

import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

@Component
public class DataBootstrapRunner implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(DataBootstrapRunner.class);

    private final JdbcTemplate jdbc;
    private final PasswordEncoder passwordEncoder;
    private final boolean seedDemoCatalog;
    private final boolean seedDemoOrders;
    private final String adminEmail;
    private final String adminPassword;
    private final String adminName;
    private final String deliveryEmail;
    private final String deliveryPassword;
    private final String deliveryName;
    private final String customerEmail;
    private final String customerPassword;
    private final String customerName;

    public DataBootstrapRunner(
            JdbcTemplate jdbc,
            PasswordEncoder passwordEncoder,
            @Value("${app.seed.demo-catalog:true}") boolean seedDemoCatalog,
            @Value("${app.seed.demo-orders:false}") boolean seedDemoOrders,
            @Value("${app.admin.provision-email:}") String adminEmail,
            @Value("${app.admin.provision-password:}") String adminPassword,
            @Value("${app.admin.provision-name:SmartBite Admin}") String adminName,
            @Value("${app.delivery.provision-email:}") String deliveryEmail,
            @Value("${app.delivery.provision-password:}") String deliveryPassword,
            @Value("${app.delivery.provision-name:SmartBite Delivery Rider}") String deliveryName,
            @Value("${app.customer.provision-email:}") String customerEmail,
            @Value("${app.customer.provision-password:}") String customerPassword,
            @Value("${app.customer.provision-name:Nimal Perera}") String customerName
    ) {
        this.jdbc = jdbc;
        this.passwordEncoder = passwordEncoder;
        this.seedDemoCatalog = seedDemoCatalog;
        this.seedDemoOrders = seedDemoOrders;
        this.adminEmail = adminEmail;
        this.adminPassword = adminPassword;
        this.adminName = adminName;
        this.deliveryEmail = deliveryEmail;
        this.deliveryPassword = deliveryPassword;
        this.deliveryName = deliveryName;
        this.customerEmail = customerEmail;
        this.customerPassword = customerPassword;
        this.customerName = customerName;
    }

    @Override
    public void run(ApplicationArguments args) {
        String adminId = provisionUserIfConfigured(adminEmail, adminPassword, adminName, "ADMIN", "+94110000100");
        String deliveryId = provisionUserIfConfigured(deliveryEmail, deliveryPassword, deliveryName, "DELIVERY_PERSON", "+94770000200");
        String customerId = provisionUserIfConfigured(customerEmail, customerPassword, customerName, "CUSTOMER", "+94770000300");

        if (seedDemoCatalog) {
            Integer catCount = jdbc.queryForObject("SELECT COUNT(*) FROM categories", Integer.class);
            if (catCount == null || catCount == 0) {
                seedCategories();
            }
            Integer prodCount = jdbc.queryForObject("SELECT COUNT(*) FROM products", Integer.class);
            if (prodCount == null || prodCount == 0) {
                seedProducts();
            }
        }

        if (seedDemoOrders && customerId != null && deliveryId != null) {
            Integer orderCount = jdbc.queryForObject("SELECT COUNT(*) FROM orders", Integer.class);
            if (orderCount == null || orderCount == 0) {
                seedFictionalDemoOrders(adminId != null ? adminId : customerId, customerId, deliveryId);
            }
        }
    }

    private String provisionUserIfConfigured(
            String rawEmail, String rawPassword, String fullName, String role, String phone
    ) {
        if (rawEmail == null || rawEmail.isBlank() || rawPassword == null || rawPassword.isBlank()) {
            return null;
        }
        String email = rawEmail.trim().toLowerCase();
        String now = Instant.now().toString();
        List<String> existingIds = jdbc.queryForList("SELECT id FROM users WHERE email = ?", String.class, email);
        if (!existingIds.isEmpty()) {
            String existingId = existingIds.get(0);
            jdbc.update(
                    "UPDATE users SET role = ?, full_name = ?, is_active = 1, password_hash = ?, updated_at = ? WHERE id = ?",
                    role,
                    fullName.trim(),
                    passwordEncoder.encode(rawPassword),
                    now,
                    existingId
            );
            log.info("Provisioned SmartBite {} account for {}", role, email);
            return existingId;
        } else {
            String newId = UUID.randomUUID().toString();
            jdbc.update(
                    "INSERT INTO users (id, full_name, email, phone_number, password_hash, role, is_active, is_available, created_at, updated_at) "
                            + "VALUES (?, ?, ?, ?, ?, ?, 1, 1, ?, ?)",
                    newId,
                    fullName.trim(),
                    email,
                    phone,
                    passwordEncoder.encode(rawPassword),
                    role,
                    now,
                    now
            );
            log.info("Created SmartBite {} account for {}", role, email);
            return newId;
        }
    }

    private void seedCategories() {
        String now = Instant.now().toString();
        List<String[]> cats = List.of(
                new String[]{"cat-burgers", "Burgers", "Grilled and crispy gourmet burgers", "/api/v1/uploads/catalog/prod_3_cheese_burger.jpg"},
                new String[]{"cat-pizza", "Pizza", "Freshly baked stone-oven pizzas", "/api/v1/uploads/catalog/prod_4_chicken_pizza.jpg"},
                new String[]{"cat-fried-rice", "Fried Rice", "Wok-tossed Sri Lankan & Chinese fried rice", "/api/v1/uploads/catalog/prod_6_chicken_fried_rice.jpg"},
                new String[]{"cat-kottu", "Kottu", "Classic Sri Lankan street-style kottu roti", "/api/v1/uploads/catalog/prod_9_cheese_kottu.jpg"},
                new String[]{"cat-noodles", "Noodles", "Stir-fried noodles with fresh vegetables", "/api/v1/uploads/catalog/prod_11_chicken_noodles.jpg"},
                new String[]{"cat-snacks", "Snacks", "Crispy short eats and sides", "/api/v1/uploads/catalog/prod_12_french_fries.jpg"},
                new String[]{"cat-desserts", "Desserts", "Cakes, ice cream, and sweet treats", "/api/v1/uploads/catalog/prod_14_chocolate_cake.jpg"},
                new String[]{"cat-juice", "Fresh Juice", "Chilled natural fruit juices", "/api/v1/uploads/catalog/prod_16_mango_juice.jpg"},
                new String[]{"cat-drinks", "Soft Drinks", "Sparkling sodas and bottled beverages", "/api/v1/uploads/catalog/prod_19_sparkling_cola.jpg"},
                new String[]{"cat-tea-coffee", "Tea and Coffee", "Ceylon tea and freshly brewed coffee", "/api/v1/uploads/catalog/prod_22_ceylon_milk_tea.jpg"}
        );
        for (String[] c : cats) {
            jdbc.update(
                    "INSERT OR IGNORE INTO categories (id, name, description, image_ref, is_active, created_at) VALUES (?, ?, ?, ?, 1, ?)",
                    c[0], c[1], c[2], c[3], now
            );
        }
        log.info("Seeded {} SmartBite categories", cats.size());
    }

    private void seedProducts() {
        String now = Instant.now().toString();
        // {id, categoryId, name, description, priceCents, imageRef, discountEnabled, discountPct}
        Object[][] items = new Object[][]{
                {"prod-1", "cat-burgers", "Chicken Burger", "Char-grilled chicken patty with lettuce and house mayo.", 85000, "/api/v1/uploads/catalog/prod_1_chicken_burger.jpg", 0, 0},
                {"prod-2", "cat-burgers", "Crispy Chicken Burger", "Crunchy spiced chicken fillet with coleslaw.", 98000, "/api/v1/uploads/catalog/prod_2_crispy_chicken_burger.jpg", 0, 0},
                {"prod-3", "cat-burgers", "Cheese Burger", "Juicy beef patty topped with melted cheddar cheese.", 105000, "/api/v1/uploads/catalog/prod_3_cheese_burger.jpg", 1, 20},
                {"prod-4", "cat-pizza", "Chicken Pizza", "Wood-fired pizza with roast chicken and mozzarella.", 220000, "/api/v1/uploads/catalog/prod_4_chicken_pizza.jpg", 0, 0},
                {"prod-5", "cat-pizza", "Vegetable Pizza", "Bell peppers, mushrooms, olives, and sweet corn.", 185000, "/api/v1/uploads/catalog/prod_5_vegetable_pizza.jpg", 0, 0},
                {"prod-6", "cat-fried-rice", "Chicken Fried Rice", "Fragrant basmati rice tossed with roast chicken and egg.", 115000, "/api/v1/uploads/catalog/prod_6_chicken_fried_rice.jpg", 0, 0},
                {"prod-7", "cat-fried-rice", "Seafood Fried Rice", "Prawns, cuttlefish, and seasonal vegetables.", 145000, "/api/v1/uploads/catalog/prod_7_seafood_fried_rice.jpg", 0, 0},
                {"prod-8", "cat-kottu", "Chicken Kottu", "Chopped godamba roti stir-fried with spicy chicken curry.", 110000, "/api/v1/uploads/catalog/prod_8_chicken_kottu.jpg", 0, 0},
                {"prod-9", "cat-kottu", "Cheese Kottu", "Creamy Sri Lankan chicken kottu loaded with melted cheese.", 135000, "/api/v1/uploads/catalog/prod_9_cheese_kottu.jpg", 1, 15},
                {"prod-10", "cat-noodles", "Vegetable Noodles", "Wok-tossed noodles with crisp carrots, leeks, and cabbage.", 85000, "/api/v1/uploads/catalog/prod_10_vegetable_noodles.jpg", 0, 0},
                {"prod-11", "cat-noodles", "Chicken Noodles", "Savory stir-fried noodles with spiced chicken strips.", 105000, "/api/v1/uploads/catalog/prod_11_chicken_noodles.jpg", 0, 0},
                {"prod-12", "cat-snacks", "French Fries", "Golden salted potato fries served with tomato sauce.", 55000, "/api/v1/uploads/catalog/prod_12_french_fries.jpg", 0, 0},
                {"prod-13", "cat-snacks", "Chicken Rolls", "Two crispy Sri Lankan spiced chicken & potato rolls.", 45000, "/api/v1/uploads/catalog/prod_13_chicken_rolls.jpg", 0, 0},
                {"prod-14", "cat-desserts", "Chocolate Cake", "Rich double-layer fudge chocolate cake slice.", 65000, "/api/v1/uploads/catalog/prod_14_chocolate_cake.jpg", 0, 0},
                {"prod-15", "cat-desserts", "Vanilla Ice Cream", "Two scoops of creamy Madagascar vanilla ice cream.", 48000, "/api/v1/uploads/catalog/prod_15_vanilla_ice_cream.jpg", 0, 0},
                {"prod-16", "cat-juice", "Mango Juice", "Freshly blended Sri Lankan Karthakolomban mango juice.", 52000, "/api/v1/uploads/catalog/prod_16_mango_juice.jpg", 0, 0},
                {"prod-17", "cat-juice", "Orange Juice", "Chilled freshly squeezed sweet orange juice.", 58000, "/api/v1/uploads/catalog/prod_17_orange_juice.jpg", 0, 0},
                {"prod-18", "cat-juice", "Watermelon Juice", "Refreshing pure watermelon juice with a hint of lime.", 45000, "/api/v1/uploads/catalog/prod_18_watermelon_juice.jpg", 0, 0},
                {"prod-19", "cat-drinks", "Sparkling Cola", "Chilled 330ml carbonated cola soft drink.", 28000, "/api/v1/uploads/catalog/prod_19_sparkling_cola.jpg", 0, 0},
                {"prod-20", "cat-drinks", "Ginger Beer", "Classic Sri Lankan spiced ginger beer (330ml).", 26000, "/api/v1/uploads/catalog/prod_20_ginger_beer.jpg", 0, 0},
                {"prod-21", "cat-tea-coffee", "Iced Coffee", "Chilled Ceylon coffee blended with milk and vanilla.", 55000, "/api/v1/uploads/catalog/prod_21_iced_coffee.jpg", 0, 0},
                {"prod-22", "cat-tea-coffee", "Ceylon Milk Tea", "Hot aromatic Ceylon tea brewed with fresh milk.", 32000, "/api/v1/uploads/catalog/prod_22_ceylon_milk_tea.jpg", 0, 0}
        };

        for (Object[] p : items) {
            jdbc.update(
                    "INSERT OR IGNORE INTO products (id, category_id, name, description, price_cents, image_ref, is_available, "
                            + "discount_enabled, discount_percentage, created_at, updated_at) "
                            + "VALUES (?, ?, ?, ?, ?, ?, 1, ?, ?, ?, ?)",
                    p[0], p[1], p[2], p[3], p[4], p[5], p[6], p[7], now, now
            );
        }
        log.info("Seeded {} SmartBite products (including sample active offers)", items.length);
    }

    /**
     * Seeds two fictional completed demonstration orders and reviews once on a fresh cloud DB.
     * Contains zero real customer personal data and never overwrites existing records.
     */
    private void seedFictionalDemoOrders(String adminId, String customerId, String deliveryId) {
        String now = Instant.now().toString();
        String addrId = "addr-demo-1";
        jdbc.update(
                "INSERT OR IGNORE INTO addresses (id, customer_id, recipient_name, contact_number, street_address, city, delivery_instructions, is_default, created_at, updated_at) "
                        + "VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?, ?)",
                addrId, customerId, customerName.trim(), "0770001234",
                "120 Galle Road", "Colombo 03", "Call on arrival at main gate", now, now
        );

        String addrSnapshot = customerName.trim() + " (0770001234), 120 Galle Road, Colombo 03";

        // Demo Order 1: Discounted Cheese Burger (20% OFF: Rs. 840.00 + Rs. 250.00 = Rs. 1090.00)
        String ord1 = "ord-demo-1001";
        jdbc.update(
                "INSERT INTO orders (id, order_reference, customer_id, delivery_address_snapshot, customer_instructions, "
                        + "order_status, payment_method, payment_status, subtotal_cents, delivery_fee_cents, total_cents, checkout_request_id, created_at, updated_at) "
                        + "VALUES (?, 'SB-1001', ?, ?, 'Less spicy please', 'DELIVERED', 'CASH_ON_DELIVERY', 'PAID', 84000, 25000, 109000, 'seed-chk-1001', ?, ?)",
                ord1, customerId, addrSnapshot, now, now
        );
        jdbc.update(
                "INSERT INTO order_items (id, order_id, product_id, product_name_snapshot, unit_price_cents_snapshot, "
                        + "original_unit_price_cents, discount_percentage_applied, discount_amount_cents, quantity, line_total_cents) "
                        + "VALUES ('oi-demo-1001', ?, 'prod-3', 'Cheese Burger', 84000, 105000, 20, 21000, 1, 84000)",
                ord1
        );
        jdbc.update(
                "INSERT INTO payments (id, order_id, payment_method, amount_cents, payment_status, collected_by_user_id, collected_at) "
                        + "VALUES ('pay-demo-1001', ?, 'CASH_ON_DELIVERY', 109000, 'PAID', ?, ?)",
                ord1, deliveryId, now
        );
        jdbc.update(
                "INSERT INTO delivery_assignments (id, order_id, delivery_person_id, assignment_status, assigned_at, accepted_at, picked_up_at, completed_at) "
                        + "VALUES ('asg-demo-1001', ?, ?, 'COMPLETED', ?, ?, ?, ?)",
                ord1, deliveryId, now, now, now, now
        );
        jdbc.update(
                "INSERT INTO order_status_history (id, order_id, previous_status, new_status, updated_by_user_id, note, created_at) "
                        + "VALUES ('osh-demo-1', ?, NULL, 'PENDING', ?, 'Demo order placed', ?),"
                        + "('osh-demo-2', ?, 'PENDING', 'DELIVERED', ?, 'Demo order delivered and COD settled', ?)",
                ord1, customerId, now, ord1, deliveryId, now
        );
        jdbc.update(
                "INSERT INTO reviews (id, order_id, customer_id, rating, comment, delivery_rating, delivery_comment, delivery_person_id, created_at, updated_at) "
                        + "VALUES ('rev-demo-1001', ?, ?, 5, 'Juicy cheese burger and great 20% offer!', 5, 'Fast, polite delivery rider!', ?, ?, ?)",
                ord1, customerId, deliveryId, now, now
        );

        // Demo Order 2: Chicken Fried Rice + Ceylon Milk Tea (Rs. 1470.00 + Rs. 250.00 = Rs. 1720.00)
        String ord2 = "ord-demo-1002";
        jdbc.update(
                "INSERT INTO orders (id, order_reference, customer_id, delivery_address_snapshot, customer_instructions, "
                        + "order_status, payment_method, payment_status, subtotal_cents, delivery_fee_cents, total_cents, checkout_request_id, created_at, updated_at) "
                        + "VALUES (?, 'SB-1002', ?, ?, 'Extra chili paste', 'DELIVERED', 'CASH_ON_DELIVERY', 'PAID', 147000, 25000, 172000, 'seed-chk-1002', ?, ?)",
                ord2, customerId, addrSnapshot, now, now
        );
        jdbc.update(
                "INSERT INTO order_items (id, order_id, product_id, product_name_snapshot, unit_price_cents_snapshot, "
                        + "original_unit_price_cents, discount_percentage_applied, discount_amount_cents, quantity, line_total_cents) "
                        + "VALUES ('oi-demo-1002a', ?, 'prod-6', 'Chicken Fried Rice', 115000, 115000, 0, 0, 1, 115000),"
                        + "('oi-demo-1002b', ?, 'prod-22', 'Ceylon Milk Tea', 32000, 32000, 0, 0, 1, 32000)",
                ord2, ord2
        );
        jdbc.update(
                "INSERT INTO payments (id, order_id, payment_method, amount_cents, payment_status, collected_by_user_id, collected_at) "
                        + "VALUES ('pay-demo-1002', ?, 'CASH_ON_DELIVERY', 172000, 'PAID', ?, ?)",
                ord2, deliveryId, now
        );
        jdbc.update(
                "INSERT INTO delivery_assignments (id, order_id, delivery_person_id, assignment_status, assigned_at, accepted_at, picked_up_at, completed_at) "
                        + "VALUES ('asg-demo-1002', ?, ?, 'COMPLETED', ?, ?, ?, ?)",
                ord2, deliveryId, now, now, now, now
        );
        jdbc.update(
                "INSERT INTO order_status_history (id, order_id, previous_status, new_status, updated_by_user_id, note, created_at) "
                        + "VALUES ('osh-demo-3', ?, NULL, 'PENDING', ?, 'Demo order placed', ?),"
                        + "('osh-demo-4', ?, 'PENDING', 'DELIVERED', ?, 'Demo order delivered and COD settled', ?)",
                ord2, customerId, now, ord2, adminId, now
        );
        jdbc.update(
                "INSERT INTO reviews (id, order_id, customer_id, rating, comment, delivery_rating, delivery_comment, delivery_person_id, created_at, updated_at) "
                        + "VALUES ('rev-demo-1002', ?, ?, 5, 'Fresh fried rice and hot Ceylon milk tea.', 4, 'Arrived warm and neatly packed.', ?, ?, ?)",
                ord2, customerId, deliveryId, now, now
        );
        log.info("Seeded 2 fictional SmartBite demonstration orders and reviews");
    }
}
