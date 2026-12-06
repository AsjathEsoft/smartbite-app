package com.smartbite.controller;

import com.smartbite.dto.SmartBiteDtos.AddressRequest;
import com.smartbite.dto.SmartBiteDtos.CartItemRequest;
import com.smartbite.dto.SmartBiteDtos.PlaceOrderRequest;
import com.smartbite.dto.SmartBiteDtos.ReviewRequest;
import com.smartbite.dto.SmartBiteDtos.StatusNoteRequest;
import com.smartbite.security.AuthenticatedUser;
import com.smartbite.service.CatalogService;
import com.smartbite.service.CustomerService;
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

@RestController
@RequestMapping("/api/v1/customer")
public class CustomerController {

    private final CatalogService catalogService;
    private final CustomerService customerService;
    private final OrderService orderService;

    public CustomerController(
            CatalogService catalogService,
            CustomerService customerService,
            OrderService orderService
    ) {
        this.catalogService = catalogService;
        this.customerService = customerService;
        this.orderService = orderService;
    }

    // --- Catalog Browsing ---
    @GetMapping("/categories")
    public Map<String, Object> listCategories() {
        return Map.of("data", catalogService.listCategories(true));
    }

    @GetMapping("/products")
    public Map<String, Object> listProducts(
            @RequestParam(required = false) String categoryId,
            @RequestParam(required = false) String search
    ) {
        return Map.of(
                "data", catalogService.listProducts(true, categoryId, search),
                "delivery_fee_cents", orderService.getDeliveryFeeCents()
        );
    }

    @GetMapping("/products/{id}")
    public Map<String, Object> getProduct(@PathVariable String id) {
        return Map.of("data", catalogService.getProduct(id));
    }

    // --- Addresses ---
    @GetMapping("/addresses")
    public Map<String, Object> listAddresses(Authentication auth) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", customerService.listAddresses(customer.getId()));
    }

    @PostMapping("/addresses")
    public ResponseEntity<Map<String, Object>> createAddress(
            Authentication auth,
            @Valid @RequestBody AddressRequest req
    ) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(Map.of("data", customerService.createAddress(customer.getId(), req)));
    }

    @PutMapping("/addresses/{id}")
    public Map<String, Object> updateAddress(
            Authentication auth,
            @PathVariable String id,
            @Valid @RequestBody AddressRequest req
    ) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", customerService.updateAddress(customer.getId(), id, req));
    }

    @DeleteMapping("/addresses/{id}")
    public Map<String, Object> deleteAddress(Authentication auth, @PathVariable String id) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        customerService.deleteAddress(customer.getId(), id);
        return Map.of("deleted", true, "id", id);
    }

    // --- Favourites ---
    @GetMapping("/favourites")
    public Map<String, Object> listFavourites(Authentication auth) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", customerService.listFavourites(customer.getId()));
    }

    @PostMapping("/favourites/{productId}")
    public ResponseEntity<Map<String, Object>> addFavourite(Authentication auth, @PathVariable String productId) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        customerService.addFavourite(customer.getId(), productId);
        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of("added", true, "product_id", productId));
    }

    @DeleteMapping("/favourites/{productId}")
    public Map<String, Object> removeFavourite(Authentication auth, @PathVariable String productId) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        customerService.removeFavourite(customer.getId(), productId);
        return Map.of("removed", true, "product_id", productId);
    }

    // --- Cart ---
    @GetMapping("/cart")
    public Map<String, Object> listCart(Authentication auth) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        return Map.of(
                "data", customerService.listCart(customer.getId()),
                "delivery_fee_cents", orderService.getDeliveryFeeCents()
        );
    }

    @PutMapping("/cart")
    public Map<String, Object> upsertCart(Authentication auth, @Valid @RequestBody CartItemRequest req) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        return Map.of(
                "data", customerService.upsertCartItem(customer.getId(), req),
                "delivery_fee_cents", orderService.getDeliveryFeeCents()
        );
    }

    @DeleteMapping("/cart/{productId}")
    public Map<String, Object> removeCartItem(Authentication auth, @PathVariable String productId) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        customerService.removeCartItem(customer.getId(), productId);
        return Map.of("removed", true, "product_id", productId);
    }

    @DeleteMapping("/cart")
    public Map<String, Object> clearCart(Authentication auth) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        customerService.clearCart(customer.getId());
        return Map.of("cleared", true);
    }

    // --- Orders & Reviews ---
    @PostMapping("/orders")
    public ResponseEntity<Map<String, Object>> placeOrder(
            Authentication auth,
            @Valid @RequestBody PlaceOrderRequest req
    ) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(Map.of("data", orderService.placeOrder(customer.getId(), req)));
    }

    @GetMapping("/orders")
    public Map<String, Object> listOrders(Authentication auth) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", orderService.listOrdersForCustomer(customer.getId()));
    }

    @GetMapping("/orders/{id}")
    public Map<String, Object> getOrder(Authentication auth, @PathVariable String id) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", orderService.getOrderForCustomer(customer.getId(), id));
    }

    @PostMapping("/orders/{id}/cancel")
    public Map<String, Object> cancelOrder(
            Authentication auth,
            @PathVariable String id,
            @RequestBody(required = false) StatusNoteRequest req
    ) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        String note = req != null ? req.note() : null;
        return Map.of("data", orderService.cancelOrderByCustomer(customer.getId(), id, note));
    }

    @PostMapping("/orders/{id}/review")
    public Map<String, Object> submitReview(
            Authentication auth,
            @PathVariable String id,
            @Valid @RequestBody ReviewRequest req
    ) {
        AuthenticatedUser customer = (AuthenticatedUser) auth.getPrincipal();
        return Map.of("data", orderService.upsertReview(customer.getId(), id, req));
    }
}
