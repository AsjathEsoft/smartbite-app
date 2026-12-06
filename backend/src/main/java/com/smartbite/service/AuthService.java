package com.smartbite.service;

import com.smartbite.dto.AuthDtos.ChangePasswordRequest;
import com.smartbite.dto.AuthDtos.CustomerRegisterRequest;
import com.smartbite.dto.AuthDtos.LoginRequest;
import com.smartbite.dto.AuthDtos.UpdateProfileRequest;
import com.smartbite.exception.ApiException;
import com.smartbite.model.UserAccount;
import com.smartbite.repository.UserRepository;
import com.smartbite.security.AuthenticatedUser;
import com.smartbite.security.TokenHashUtil;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuthService {

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final long sessionTtlHours;

    public AuthService(
            UserRepository userRepository,
            PasswordEncoder passwordEncoder,
            @Value("${app.session.ttl-hours:168}") long sessionTtlHours
    ) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
        this.sessionTtlHours = sessionTtlHours;
    }

    @Transactional
    public Map<String, Object> registerCustomer(CustomerRegisterRequest req) {
        if (!req.password().equals(req.passwordConfirmation())) {
            throw ApiException.validation("Password and password confirmation do not match.");
        }
        String email = req.email().trim().toLowerCase();
        if (userRepository.findByEmail(email).isPresent()) {
            throw ApiException.conflict("EMAIL_EXISTS", "An account with this email already exists.");
        }

        String now = Instant.now().toString();
        // Public registration always assigns the CUSTOMER role.
        UserAccount customer = new UserAccount(
                UUID.randomUUID().toString(),
                req.fullName().trim(),
                email,
                req.phoneNumber().trim(),
                passwordEncoder.encode(req.password()),
                "CUSTOMER",
                true,
                true,
                now,
                now
        );
        userRepository.insertUser(customer);
        return issueSessionPayload(customer);
    }

    @Transactional
    public Map<String, Object> loginWithRequiredRole(LoginRequest req, String requiredRole) {
        String email = req.email().trim().toLowerCase();
        UserAccount user = userRepository.findByEmail(email)
                .orElseThrow(() -> ApiException.unauthorized("Invalid email or password."));

        if (!passwordEncoder.matches(req.password(), user.getPasswordHash())) {
            throw ApiException.unauthorized("Invalid email or password.");
        }
        if (!user.isActive()) {
            throw ApiException.forbidden("This account has been deactivated.");
        }
        if (!requiredRole.equals(user.getRole())) {
            throw ApiException.forbidden("This account cannot sign in through this application.");
        }
        return issueSessionPayload(user);
    }

    @Transactional
    public void logout(String rawToken) {
        if (rawToken != null && !rawToken.isBlank()) {
            userRepository.revokeSessionByTokenHash(TokenHashUtil.sha256Hex(rawToken), Instant.now().toString());
        }
    }

    public Map<String, Object> getProfile(AuthenticatedUser current) {
        UserAccount user = userRepository.findById(current.getId())
                .orElseThrow(() -> ApiException.notFound("User profile not found."));
        return toPublicUser(user);
    }

    @Transactional
    public Map<String, Object> updateProfile(AuthenticatedUser current, UpdateProfileRequest req) {
        String now = Instant.now().toString();
        userRepository.updateProfile(current.getId(), req.fullName().trim(), req.phoneNumber().trim(), now);
        UserAccount updated = userRepository.findById(current.getId())
                .orElseThrow(() -> ApiException.notFound("User profile not found."));
        return toPublicUser(updated);
    }

    @Transactional
    public void changePassword(AuthenticatedUser current, ChangePasswordRequest req) {
        UserAccount user = userRepository.findById(current.getId())
                .orElseThrow(() -> ApiException.notFound("User not found."));
        if (!passwordEncoder.matches(req.currentPassword(), user.getPasswordHash())) {
            throw ApiException.validation("Current password is incorrect.");
        }
        String now = Instant.now().toString();
        userRepository.updatePasswordHash(user.getId(), passwordEncoder.encode(req.newPassword()), now);
    }

    private Map<String, Object> issueSessionPayload(UserAccount user) {
        String rawToken = TokenHashUtil.generateOpaqueToken();
        String tokenHash = TokenHashUtil.sha256Hex(rawToken);
        String now = Instant.now().toString();
        String expiresAt = Instant.now().plus(sessionTtlHours, ChronoUnit.HOURS).toString();
        userRepository.insertSession(UUID.randomUUID().toString(), user.getId(), tokenHash, now, expiresAt);

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("access_token", rawToken);
        result.put("token_type", "Bearer");
        result.put("expires_at", expiresAt);
        result.put("user", toPublicUser(user));
        return result;
    }

    public static Map<String, Object> toPublicUser(UserAccount user) {
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("id", user.getId());
        map.put("full_name", user.getFullName());
        map.put("email", user.getEmail());
        map.put("phone_number", user.getPhoneNumber());
        map.put("role", user.getRole());
        map.put("is_active", user.isActive());
        map.put("is_available", user.isAvailable());
        map.put("created_at", user.getCreatedAt());
        map.put("updated_at", user.getUpdatedAt());
        return map;
    }
}
