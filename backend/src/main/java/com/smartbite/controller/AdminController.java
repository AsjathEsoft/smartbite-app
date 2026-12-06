package com.smartbite.controller;

import com.smartbite.dto.SmartBiteDtos.AccountStatusRequest;
import com.smartbite.dto.SmartBiteDtos.AssignDeliveryRequest;
import com.smartbite.dto.SmartBiteDtos.CategoryRequest;
import com.smartbite.dto.SmartBiteDtos.CreateDeliveryPersonRequest;
import com.smartbite.dto.SmartBiteDtos.ProductRequest;
import com.smartbite.dto.SmartBiteDtos.StatusNoteRequest;
import com.smartbite.dto.SmartBiteDtos.UpdateDeliveryPersonRequest;
import com.smartbite.security.AuthenticatedUser;
import com.smartbite.service.AdminService;
import com.smartbite.service.CatalogService;
import com.smartbite.service.OrderService;
import jakarta.validation.Valid;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/v1/admin")
public class AdminController {

    private final AdminService adminService;
    private final CatalogService catalogService;
    private final OrderService orderService;

    public AdminController(
            AdminService adminService,
            CatalogService catalogService,
            OrderService orderService
    ) {
        this.adminService = adminService;
        this.catalogService = catalogService;
        this.orderService = orderService;
    }

    @GetMapping("/dashboard")
    public Map<String, Object> dashboard() {
        return adminService.getDashboard();
    }

    // --- Categories ---
    @GetMapping("/categories")
    public Map<String, Object> listCategories() {
        return Map.of("data", catalogService.listCategories(false));
    }

    @PostMapping("/categories")
    public ResponseEntity<Map<String, Object>> createCategory(@Valid @RequestBody CategoryRequest req) {
        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of("data", catalogService.createCategory(req)));
    }

    @PutMapping("/categories/{id}")
    public Map<String, Object> updateCategory(@PathVariable String id, @Valid @RequestBody CategoryRequest req) {
        return Map.of("data", catalogService.updateCategory(id, req));
    }

    @DeleteMapping("/categories/{id}")
    public Map<String, Object> deleteCategory(@PathVariable String id) {
        catalogService.deleteCategory(id);
        return Map.of("deleted", true, "id", id);
    }

    // --- Products ---
    @GetMapping("/products")
    public Map<String, Object> listProducts(
            @RequestParam(required = false) String categoryId,
            @RequestParam(required = false) String search
    ) {
        return Map.of("data", catalogService.listProducts(false, categoryId, search));
    }

    @PostMapping("/products")
    public ResponseEntity<Map<String, Object>> createProduct(@Valid @RequestBody ProductRequest req) {
        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of("data", catalogService.createProduct(req)));
    }

    @PutMapping("/products/{id}")
    public Map<String, Object> updateProduct(@PathVariable String id, @Valid @RequestBody ProductRequest req) {
        return Map.of("data", catalogService.updateProduct(id, req));
    }

    @DeleteMapping("/products/{id}")
    public Map<String, Object> deleteProduct(@PathVariable String id) {
        return catalogService.deleteOrDeactivateProduct(id);
    }

    @PostMapping("/uploads/image")
    public ResponseEntity<Map<String, Object>> uploadImage(
            @RequestParam("file") MultipartFile file,
            @RequestParam(value = "type", required = false, defaultValue = "product") String type
    ) {
        String urlPath = catalogService.saveUploadedImage(file, type);
        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of("image_ref", urlPath));
    }

    // --- Customers ---
    @GetMapping("/customers")
    public Map<String, Object> listCustomers(@RequestParam(required = false) String search) {
        return Map.of("data", adminService.listCustomers(search));
    }

    @PutMapping("/customers/{id}/status")
    public Map<String, Object> updateCustomerStatus(
            @PathVariable String id,
            @Valid @RequestBody AccountStatusRequest req
    ) {
        return Map.of("data", adminService.setCustomerActive(id, req.isActive()));
    }

    // --- Delivery Persons ---
    @GetMapping("/delivery-persons")
    public Map<String, Object> listDeliveryPersons(@RequestParam(required = false) String search) {
        return Map.of("data", adminService.listDeliveryPersons(search));
    }

    @PostMapping("/delivery-persons")
    public ResponseEntity<Map<String, Object>> createDeliveryPerson(@Valid @RequestBody CreateDeliveryPersonRequest req) {
        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of("data", adminService.createDeliveryPerson(req)));
    }

    @PutMapping("/delivery-persons/{id}")
    public Map<String, Object> updateDeliveryPerson(
            @PathVariable String id,
            @Valid @RequestBody UpdateDeliveryPersonRequest req
    ) {
        return Map.of("data", adminService.updateDeliveryPerson(id, req));
    }

    // --- Orders & Assignments ---
    @GetMapping("/orders")
    public Map<String, Object> listOrders(@RequestParam(required = false) String status) {
        return Map.of("data", orderService.listAllOrdersForAdmin(status));
    }

    @GetMapping("/orders/{id}")
    public Map<String, Object> getOrder(@PathVariable String id) {
        return Map.of("data", orderService.getOrderForAdmin(id));
    }

    @PostMapping("/orders/{id}/accept")
    public Map<String, Object> acceptOrder(
            Authentication auth,
            @PathVariable String id,
            @RequestBody(required = false) StatusNoteRequest req
    ) {
        AuthenticatedUser admin = (AuthenticatedUser) auth.getPrincipal();
        String note = (req != null && req.note() != null) ? req.note() : "Order accepted by admin";
        return Map.of("data", orderService.updateOrderStatusByAdmin(admin.getId(), id, "PENDING", "ACCEPTED", note));
    }

    @PostMapping("/orders/{id}/reject")
    public Map<String, Object> rejectOrder(
            Authentication auth,
            @PathVariable String id,
            @RequestBody(required = false) StatusNoteRequest req
    ) {
        AuthenticatedUser admin = (AuthenticatedUser) auth.getPrincipal();
        String note = (req != null && req.note() != null) ? req.note() : "Order rejected by admin";
        return Map.of("data", orderService.updateOrderStatusByAdmin(admin.getId(), id, "PENDING", "REJECTED", note));
    }

    @PostMapping("/orders/{id}/preparing")
    public Map<String, Object> markPreparing(
            Authentication auth,
            @PathVariable String id,
            @RequestBody(required = false) StatusNoteRequest req
    ) {
        AuthenticatedUser admin = (AuthenticatedUser) auth.getPrincipal();
        String note = (req != null && req.note() != null) ? req.note() : "Kitchen is preparing food";
        return Map.of("data", orderService.updateOrderStatusByAdmin(admin.getId(), id, "ACCEPTED", "PREPARING", note));
    }

    @PostMapping("/orders/{id}/ready")
    public Map<String, Object> markReadyForPickup(
            Authentication auth,
            @PathVariable String id,
            @RequestBody(required = false) StatusNoteRequest req
    ) {
        AuthenticatedUser admin = (AuthenticatedUser) auth.getPrincipal();
        String note = (req != null && req.note() != null) ? req.note() : "Order ready for pickup";
        return Map.of("data", orderService.updateOrderStatusByAdmin(admin.getId(), id, "PREPARING", "READY_FOR_PICKUP", note));
    }

    @PostMapping("/orders/{id}/assign-delivery")
    public Map<String, Object> assignDelivery(
            Authentication auth,
            @PathVariable String id,
            @Valid @RequestBody AssignDeliveryRequest req
    ) {
        AuthenticatedUser admin = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", orderService.assignDeliveryPerson(admin.getId(), id, req.deliveryPersonId()));
    }

    @GetMapping("/reports/revenue")
    public Map<String, Object> revenueReport() {
        return adminService.getReports();
    }

    @GetMapping("/reports")
    public Map<String, Object> reports() {
        return adminService.getReports();
    }

    @GetMapping("/reviews")
    public Map<String, Object> listReviews(
            @RequestParam(required = false) String search,
            @RequestParam(required = false) Integer rating
    ) {
        return adminService.getReviewsReport(search, rating);
    }
}
