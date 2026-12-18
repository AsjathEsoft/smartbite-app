package com.smartbite.controller;

import com.smartbite.dto.AuthDtos.ChangePasswordRequest;
import com.smartbite.dto.AuthDtos.CustomerRegisterRequest;
import com.smartbite.dto.AuthDtos.LoginRequest;
import com.smartbite.dto.AuthDtos.UpdateProfileRequest;
import com.smartbite.security.AuthenticatedUser;
import com.smartbite.service.AuthService;
import jakarta.validation.Valid;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    // --- Admin Authentication ---
    @PostMapping("/admin/auth/login")
    public Map<String, Object> adminLogin(@Valid @RequestBody LoginRequest req) {
        return authService.loginWithRequiredRole(req, "ADMIN");
    }

    @PostMapping("/admin/auth/logout")
    public Map<String, Object> adminLogout(Authentication authentication) {
        return logout(authentication);
    }

    @GetMapping("/admin/profile")
    public Map<String, Object> getAdminProfile(Authentication authentication) {
        return profile(authentication);
    }

    @PostMapping("/admin/auth/change-password")
    public Map<String, Object> changeAdminPassword(
            Authentication authentication,
            @Valid @RequestBody ChangePasswordRequest req
    ) {
        AuthenticatedUser user = (AuthenticatedUser) authentication.getPrincipal();
        authService.changePassword(user, req);
        return Map.of("password_changed", true);
    }

    // --- Customer Authentication ---
    @PostMapping("/customer/auth/register")
    public ResponseEntity<Map<String, Object>> customerRegister(@Valid @RequestBody CustomerRegisterRequest req) {
        return ResponseEntity.status(HttpStatus.CREATED).body(authService.registerCustomer(req));
    }

    @PostMapping("/customer/auth/login")
    public Map<String, Object> customerLogin(@Valid @RequestBody LoginRequest req) {
        return authService.loginWithRequiredRole(req, "CUSTOMER");
    }

    @PostMapping("/customer/auth/logout")
    public Map<String, Object> customerLogout(Authentication authentication) {
        return logout(authentication);
    }

    @GetMapping("/customer/profile")
    public Map<String, Object> getCustomerProfile(Authentication authentication) {
        return profile(authentication);
    }

    @PutMapping({"/customer/profile", "/admin/profile"})
    public Map<String, Object> updateCustomerProfile(
            Authentication authentication,
            @Valid @RequestBody UpdateProfileRequest req
    ) {
        AuthenticatedUser user = (AuthenticatedUser) authentication.getPrincipal();
        return Map.of("data", authService.updateProfile(user, req));
    }

    @PostMapping("/customer/auth/change-password")
    public Map<String, Object> changeCustomerPassword(
            Authentication authentication,
            @Valid @RequestBody ChangePasswordRequest req
    ) {
        AuthenticatedUser user = (AuthenticatedUser) authentication.getPrincipal();
        authService.changePassword(user, req);
        return Map.of("password_changed", true);
    }

    // --- Delivery Person Authentication ---
    @PostMapping("/delivery/auth/login")
    public Map<String, Object> deliveryLogin(@Valid @RequestBody LoginRequest req) {
        return authService.loginWithRequiredRole(req, "DELIVERY_PERSON");
    }

    @PostMapping("/delivery/auth/logout")
    public Map<String, Object> deliveryLogout(Authentication authentication) {
        return logout(authentication);
    }

    @GetMapping("/delivery/profile")
    public Map<String, Object> getDeliveryProfile(Authentication authentication) {
        return profile(authentication);
    }

    @PutMapping("/delivery/profile")
    public Map<String, Object> updateDeliveryProfile(
            Authentication authentication,
            @Valid @RequestBody UpdateProfileRequest req
    ) {
        AuthenticatedUser user = (AuthenticatedUser) authentication.getPrincipal();
        return Map.of("data", authService.updateProfile(user, req));
    }

    @PostMapping("/delivery/auth/change-password")
    public Map<String, Object> changeDeliveryPassword(
            Authentication authentication,
            @Valid @RequestBody ChangePasswordRequest req
    ) {
        AuthenticatedUser user = (AuthenticatedUser) authentication.getPrincipal();
        authService.changePassword(user, req);
        return Map.of("password_changed", true);
    }

    private Map<String, Object> logout(Authentication authentication) {
        String rawToken = authentication != null && authentication.getCredentials() != null
                ? authentication.getCredentials().toString()
                : null;
        authService.logout(rawToken);
        return Map.of("logged_out", true);
    }

    private Map<String, Object> profile(Authentication authentication) {
        AuthenticatedUser user = (AuthenticatedUser) authentication.getPrincipal();
        return Map.of("data", authService.getProfile(user));
    }
}
