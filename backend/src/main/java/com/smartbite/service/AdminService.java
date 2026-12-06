package com.smartbite.service;

import com.smartbite.dto.SmartBiteDtos.CreateDeliveryPersonRequest;
import com.smartbite.dto.SmartBiteDtos.UpdateDeliveryPersonRequest;
import com.smartbite.exception.ApiException;
import com.smartbite.model.UserAccount;
import com.smartbite.repository.CatalogRepository;
import com.smartbite.repository.OrderRepository;
import com.smartbite.repository.UserRepository;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AdminService {

    private final UserRepository userRepository;
    private final CatalogRepository catalogRepository;
    private final OrderRepository orderRepository;
    private final PasswordEncoder passwordEncoder;

    public AdminService(
            UserRepository userRepository,
            CatalogRepository catalogRepository,
            OrderRepository orderRepository,
            PasswordEncoder passwordEncoder
    ) {
        this.userRepository = userRepository;
        this.catalogRepository = catalogRepository;
        this.orderRepository = orderRepository;
        this.passwordEncoder = passwordEncoder;
    }

    public Map<String, Object> getDashboard() {
        List<UserAccount> customers = userRepository.findByRole("CUSTOMER");
        List<UserAccount> drivers = userRepository.findByRole("DELIVERY_PERSON");
        List<Map<String, Object>> products = catalogRepository.findProducts(false);
        List<Map<String, Object>> orders = orderRepository.findAllOrders(null);

        int activeCustomers = 0;
        for (UserAccount c : customers) {
            if (c.isActive()) activeCustomers++;
        }

        int availableDrivers = 0;
        for (UserAccount d : drivers) {
            if (d.isActive() && d.isAvailable()) availableDrivers++;
        }

        int availableProducts = 0;
        for (Map<String, Object> p : products) {
            if (Boolean.TRUE.equals(p.get("is_available"))) availableProducts++;
        }

        int pendingOrders = 0;
        int preparingOrders = 0;
        int activeDeliveries = 0;
        int completedOrders = 0;
        int cancelledOrders = 0;
        int rejectedOrders = 0;

        for (Map<String, Object> o : orders) {
            String st = String.valueOf(o.get("order_status"));
            switch (st) {
                case "PENDING" -> pendingOrders++;
                case "ACCEPTED", "PREPARING", "READY_FOR_PICKUP" -> preparingOrders++;
                case "PICKED_UP", "OUT_FOR_DELIVERY" -> activeDeliveries++;
                case "DELIVERED" -> completedOrders++;
                case "CANCELLED" -> cancelledOrders++;
                case "REJECTED" -> rejectedOrders++;
                default -> {}
            }
        }

        Map<String, Object> stats = new LinkedHashMap<>();
        stats.put("total_customers", customers.size());
        stats.put("active_customers", activeCustomers);
        stats.put("total_delivery_persons", drivers.size());
        stats.put("available_delivery_persons", availableDrivers);
        stats.put("total_products", products.size());
        stats.put("available_products", availableProducts);
        stats.put("total_orders", orders.size());
        stats.put("pending_orders", pendingOrders);
        stats.put("preparing_orders", preparingOrders);
        stats.put("active_deliveries", activeDeliveries);
        stats.put("completed_orders", completedOrders);
        stats.put("cancelled_orders", cancelledOrders);
        stats.put("rejected_orders", rejectedOrders);
        stats.put("total_collected_revenue_cents", orderRepository.sumPaidRevenueCents());
        stats.put("currency", "LKR");
        return stats;
    }

    public Map<String, Object> getReports() {
        List<Map<String, Object>> orders = orderRepository.findAllOrders(null);

        int pendingOrders = 0;
        int acceptedOrders = 0;
        int preparingOrders = 0;
        int readyOrders = 0;
        int activeDeliveries = 0;
        int completedOrders = 0;
        int cancelledOrders = 0;
        int rejectedOrders = 0;
        int paidOrders = 0;
        int unpaidOrders = 0;

        for (Map<String, Object> o : orders) {
            String st = String.valueOf(o.get("order_status"));
            String pay = String.valueOf(o.get("payment_status"));
            switch (st) {
                case "PENDING" -> pendingOrders++;
                case "ACCEPTED" -> acceptedOrders++;
                case "PREPARING" -> preparingOrders++;
                case "READY_FOR_PICKUP" -> readyOrders++;
                case "PICKED_UP", "OUT_FOR_DELIVERY" -> activeDeliveries++;
                case "DELIVERED" -> completedOrders++;
                case "CANCELLED" -> cancelledOrders++;
                case "REJECTED" -> rejectedOrders++;
                default -> {}
            }
            if (!"CANCELLED".equals(st) && !"REJECTED".equals(st)) {
                if ("PAID".equals(pay)) {
                    paidOrders++;
                } else {
                    unpaidOrders++;
                }
            }
        }

        ZoneId colombo = ZoneId.of("Asia/Colombo");
        LocalDate today = LocalDate.now(colombo);
        String todayStartIso = today.atStartOfDay(colombo).toInstant().toString();
        String monthStartIso = today.withDayOfMonth(1).atStartOfDay(colombo).toInstant().toString();

        Map<String, Object> report = new LinkedHashMap<>();
        report.put("total_orders", orders.size());
        report.put("pending_orders", pendingOrders);
        report.put("accepted_orders", acceptedOrders);
        report.put("preparing_orders", preparingOrders);
        report.put("ready_for_pickup_orders", readyOrders);
        report.put("active_deliveries", activeDeliveries);
        report.put("completed_orders", completedOrders);
        report.put("cancelled_orders", cancelledOrders);
        report.put("rejected_orders", rejectedOrders);
        report.put("paid_orders", paidOrders);
        report.put("unpaid_orders", unpaidOrders);
        report.put("daily_collected_revenue_cents", orderRepository.sumPaidRevenueSince(todayStartIso));
        report.put("monthly_collected_revenue_cents", orderRepository.sumPaidRevenueSince(monthStartIso));
        report.put("total_collected_revenue_cents", orderRepository.sumPaidRevenueCents());
        report.put("delivery_person_summary", orderRepository.findDriverPerformanceSummary());
        report.put("currency", "LKR");
        return report;
    }

    public List<Map<String, Object>> listReviews() {
        return orderRepository.findAllReviewsForAdmin();
    }

    public Map<String, Object> getReviewsReport(String search, Integer ratingFilter) {
        List<Map<String, Object>> all = orderRepository.findAllReviewsForAdmin();
        long foodSum = 0L;
        long deliverySum = 0L;
        int deliveryCount = 0;

        for (Map<String, Object> r : all) {
            foodSum += ((Number) r.get("rating")).longValue();
            if (r.get("delivery_rating") != null) {
                deliverySum += ((Number) r.get("delivery_rating")).longValue();
                deliveryCount++;
            }
        }

        Double avgFood = all.isEmpty() ? null : Math.round((foodSum * 100.0) / all.size()) / 100.0;
        Double avgDelivery = deliveryCount == 0 ? null : Math.round((deliverySum * 100.0) / deliveryCount) / 100.0;

        String q = search != null ? search.trim().toLowerCase() : "";
        List<Map<String, Object>> filtered = new ArrayList<>();
        for (Map<String, Object> r : all) {
            if (ratingFilter != null && ratingFilter >= 1 && ratingFilter <= 5) {
                int foodR = ((Number) r.get("rating")).intValue();
                int delivR = r.get("delivery_rating") != null ? ((Number) r.get("delivery_rating")).intValue() : -1;
                if (foodR != ratingFilter && delivR != ratingFilter) {
                    continue;
                }
            }
            if (!q.isEmpty()) {
                String ref = String.valueOf(r.getOrDefault("order_reference", "")).toLowerCase();
                String cust = String.valueOf(r.getOrDefault("customer_name", "")).toLowerCase();
                String drv = String.valueOf(r.getOrDefault("delivery_person_name", "")).toLowerCase();
                if (!ref.contains(q) && !cust.contains(q) && !drv.contains(q)) {
                    continue;
                }
            }
            filtered.add(r);
        }

        Map<String, Object> summary = new LinkedHashMap<>();
        summary.put("total_reviews", all.size());
        summary.put("average_food_rating", avgFood);
        summary.put("average_delivery_rating", avgDelivery);
        summary.put("delivery_review_count", deliveryCount);

        Map<String, Object> response = new LinkedHashMap<>();
        response.put("summary", summary);
        response.put("data", filtered);
        return response;
    }

    public List<Map<String, Object>> listCustomers(String search) {
        return filterUsers(userRepository.findByRole("CUSTOMER"), search);
    }

    @Transactional
    public Map<String, Object> setCustomerActive(String customerId, boolean active) {
        UserAccount user = userRepository.findById(customerId)
                .filter(u -> "CUSTOMER".equals(u.getRole()))
                .orElseThrow(() -> ApiException.notFound("Customer not found."));
        userRepository.updateActiveStatus(user.getId(), active, Instant.now().toString());
        return AuthService.toPublicUser(userRepository.findById(user.getId()).orElse(user));
    }

    public List<Map<String, Object>> listDeliveryPersons(String search) {
        return filterUsers(userRepository.findByRole("DELIVERY_PERSON"), search);
    }

    @Transactional
    public Map<String, Object> createDeliveryPerson(CreateDeliveryPersonRequest req) {
        String email = req.email().trim().toLowerCase();
        if (userRepository.findByEmail(email).isPresent()) {
            throw ApiException.conflict("EMAIL_EXISTS", "An account with this email already exists.");
        }
        String now = Instant.now().toString();
        UserAccount driver = new UserAccount(
                UUID.randomUUID().toString(),
                req.fullName().trim(),
                email,
                req.phoneNumber().trim(),
                passwordEncoder.encode(req.initialPassword()),
                "DELIVERY_PERSON",
                true,
                true,
                now,
                now
        );
        userRepository.insertUser(driver);
        return AuthService.toPublicUser(driver);
    }

    @Transactional
    public Map<String, Object> updateDeliveryPerson(String driverId, UpdateDeliveryPersonRequest req) {
        UserAccount driver = userRepository.findById(driverId)
                .filter(u -> "DELIVERY_PERSON".equals(u.getRole()))
                .orElseThrow(() -> ApiException.notFound("Delivery person not found."));

        String now = Instant.now().toString();
        userRepository.updateProfile(driver.getId(), req.fullName().trim(), req.phoneNumber().trim(), now);

        if (req.isActive() != null && !req.isActive()) {
            if (orderRepository.countActiveAssignmentsForDriver(driver.getId()) > 0) {
                throw ApiException.conflict(
                        "ACTIVE_ASSIGNMENTS",
                        "Cannot deactivate a delivery person with active delivery assignments."
                );
            }
            userRepository.updateActiveStatus(driver.getId(), false, now);
        } else if (req.isActive() != null && req.isActive()) {
            userRepository.updateActiveStatus(driver.getId(), true, now);
        }

        if (req.isAvailable() != null) {
            userRepository.updateAvailability(driver.getId(), req.isAvailable(), now);
        }
        return AuthService.toPublicUser(userRepository.findById(driver.getId()).orElse(driver));
    }

    private List<Map<String, Object>> filterUsers(List<UserAccount> users, String search) {
        String q = search != null ? search.trim().toLowerCase() : "";
        List<Map<String, Object>> result = new ArrayList<>();
        for (UserAccount u : users) {
            if (!q.isEmpty()) {
                boolean matches = u.getFullName().toLowerCase().contains(q)
                        || u.getEmail().toLowerCase().contains(q)
                        || u.getPhoneNumber().toLowerCase().contains(q);
                if (!matches) continue;
            }
            result.add(AuthService.toPublicUser(u));
        }
        return result;
    }
}
