package com.smartbite.controller;

import com.smartbite.security.AuthenticatedUser;
import com.smartbite.service.OrderService;
import java.util.Map;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/delivery")
public class DeliveryController {

    private final OrderService orderService;

    public DeliveryController(OrderService orderService) {
        this.orderService = orderService;
    }

    @GetMapping("/dashboard")
    public Map<String, Object> getDashboard(Authentication auth) {
        AuthenticatedUser driver = (AuthenticatedUser) auth.getPrincipal();
        return orderService.getDeliveryDashboard(driver.getId());
    }

    @PutMapping("/availability")
    public Map<String, Object> updateAvailability(
            Authentication auth,
            @RequestBody Map<String, Boolean> body
    ) {
        AuthenticatedUser driver = (AuthenticatedUser) auth.getPrincipal();
        boolean available = Boolean.TRUE.equals(body.get("is_available"));
        return orderService.updateDriverAvailability(driver.getId(), available);
    }

    @GetMapping("/assignments")
    public Map<String, Object> listAssignments(Authentication auth) {
        AuthenticatedUser driver = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", orderService.listAssignedOrdersForDriver(driver.getId()));
    }

    @GetMapping("/assignments/{id}")
    public Map<String, Object> getAssignmentDetail(Authentication auth, @PathVariable String id) {
        AuthenticatedUser driver = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", orderService.getAssignmentDetailForDriver(driver.getId(), id));
    }

    @PostMapping("/assignments/{id}/accept")
    public Map<String, Object> acceptAssignment(Authentication auth, @PathVariable String id) {
        AuthenticatedUser driver = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", orderService.acceptAssignment(driver.getId(), id));
    }

    @PostMapping("/assignments/{id}/decline")
    public Map<String, Object> declineAssignment(
            Authentication auth,
            @PathVariable String id,
            @RequestBody(required = false) Map<String, String> body
    ) {
        AuthenticatedUser driver = (AuthenticatedUser) auth.getPrincipal();
        String reason = body != null ? body.get("reason") : null;
        return Map.of("data", orderService.declineAssignment(driver.getId(), id, reason));
    }

    @PostMapping("/assignments/{id}/pickup")
    public Map<String, Object> confirmPickup(Authentication auth, @PathVariable String id) {
        AuthenticatedUser driver = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", orderService.confirmPickup(driver.getId(), id));
    }

    @PostMapping("/assignments/{id}/out-for-delivery")
    public Map<String, Object> markOutForDelivery(Authentication auth, @PathVariable String id) {
        AuthenticatedUser driver = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", orderService.markOutForDelivery(driver.getId(), id));
    }

    @PostMapping("/assignments/{id}/collect-cash")
    public Map<String, Object> collectCash(Authentication auth, @PathVariable String id) {
        AuthenticatedUser driver = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", orderService.collectCash(driver.getId(), id));
    }

    @PostMapping("/assignments/{id}/complete")
    public Map<String, Object> completeDelivery(
            Authentication auth,
            @PathVariable String id,
            @RequestBody(required = false) Map<String, Object> body
    ) {
        AuthenticatedUser driver = (AuthenticatedUser) auth.getPrincipal();
        boolean confirmCash = body != null && Boolean.TRUE.equals(body.get("confirm_cash_collected"));
        return Map.of("data", orderService.completeDelivery(driver.getId(), id, confirmCash));
    }

    @GetMapping("/history")
    public Map<String, Object> getHistory(
            Authentication auth,
            @RequestParam(required = false) String filter
    ) {
        AuthenticatedUser driver = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", orderService.listDeliveryHistoryForDriver(driver.getId(), filter));
    }

    @GetMapping("/reviews")
    public Map<String, Object> getDeliveryReviews(Authentication auth) {
        AuthenticatedUser driver = (AuthenticatedUser) auth.getPrincipal();
        return orderService.getDeliveryFeedbackForDriver(driver.getId());
    }
}
