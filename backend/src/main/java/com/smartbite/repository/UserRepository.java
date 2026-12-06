package com.smartbite.repository;

import com.smartbite.model.UserAccount;
import com.smartbite.security.AuthenticatedUser;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
public class UserRepository {

    private final JdbcTemplate jdbc;

    public UserRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<UserAccount> findByEmail(String email) {
        List<UserAccount> list = jdbc.query(
                "SELECT * FROM users WHERE email = ?",
                this::mapUser,
                email.trim().toLowerCase()
        );
        return list.isEmpty() ? Optional.empty() : Optional.of(list.get(0));
    }

    public Optional<UserAccount> findById(String id) {
        List<UserAccount> list = jdbc.query(
                "SELECT * FROM users WHERE id = ?",
                this::mapUser,
                id
        );
        return list.isEmpty() ? Optional.empty() : Optional.of(list.get(0));
    }

    public List<UserAccount> findByRole(String role) {
        return jdbc.query(
                "SELECT * FROM users WHERE role = ? ORDER BY created_at DESC",
                this::mapUser,
                role
        );
    }

    public void insertUser(UserAccount user) {
        jdbc.update(
                "INSERT INTO users (id, full_name, email, phone_number, password_hash, role, is_active, is_available, created_at, updated_at) "
                        + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                user.getId(),
                user.getFullName(),
                user.getEmail(),
                user.getPhoneNumber(),
                user.getPasswordHash(),
                user.getRole(),
                user.isActive() ? 1 : 0,
                user.isAvailable() ? 1 : 0,
                user.getCreatedAt(),
                user.getUpdatedAt()
        );
    }

    public void updateProfile(String userId, String fullName, String phoneNumber, String updatedAt) {
        jdbc.update(
                "UPDATE users SET full_name = ?, phone_number = ?, updated_at = ? WHERE id = ?",
                fullName,
                phoneNumber,
                updatedAt,
                userId
        );
    }

    public void updatePasswordHash(String userId, String passwordHash, String updatedAt) {
        jdbc.update(
                "UPDATE users SET password_hash = ?, updated_at = ? WHERE id = ?",
                passwordHash,
                updatedAt,
                userId
        );
    }

    public void updateActiveStatus(String userId, boolean active, String updatedAt) {
        jdbc.update(
                "UPDATE users SET is_active = ?, updated_at = ? WHERE id = ?",
                active ? 1 : 0,
                updatedAt,
                userId
        );
        if (!active) {
            revokeAllSessionsForUser(userId, updatedAt);
        }
    }

    public void updateAvailability(String userId, boolean available, String updatedAt) {
        jdbc.update(
                "UPDATE users SET is_available = ?, updated_at = ? WHERE id = ?",
                available ? 1 : 0,
                updatedAt,
                userId
        );
    }

    public void insertSession(String sessionId, String userId, String tokenHash, String createdAt, String expiresAt) {
        jdbc.update(
                "INSERT INTO user_sessions (id, user_id, token_hash, created_at, expires_at) VALUES (?, ?, ?, ?, ?)",
                sessionId,
                userId,
                tokenHash,
                createdAt,
                expiresAt
        );
    }

    public void revokeSessionByTokenHash(String tokenHash, String revokedAt) {
        jdbc.update(
                "UPDATE user_sessions SET revoked_at = ? WHERE token_hash = ? AND revoked_at IS NULL",
                revokedAt,
                tokenHash
        );
    }

    public void revokeAllSessionsForUser(String userId, String revokedAt) {
        jdbc.update(
                "UPDATE user_sessions SET revoked_at = ? WHERE user_id = ? AND revoked_at IS NULL",
                revokedAt,
                userId
        );
    }

    public Optional<AuthenticatedUser> findActiveUserByTokenHash(String tokenHash) {
        List<AuthenticatedUser> list = jdbc.query(
                "SELECT u.id, u.full_name, u.email, u.phone_number, u.role, u.is_active, u.is_available, s.expires_at "
                        + "FROM user_sessions s "
                        + "JOIN users u ON u.id = s.user_id "
                        + "WHERE s.token_hash = ? AND s.revoked_at IS NULL AND u.is_active = 1",
                (rs, rowNum) -> {
                    String expiresAt = rs.getString("expires_at");
                    if (Instant.parse(expiresAt).isBefore(Instant.now())) {
                        return null;
                    }
                    return new AuthenticatedUser(
                            rs.getString("id"),
                            rs.getString("full_name"),
                            rs.getString("email"),
                            rs.getString("phone_number"),
                            rs.getString("role"),
                            rs.getInt("is_active") == 1,
                            rs.getInt("is_available") == 1
                    );
                },
                tokenHash
        );
        for (AuthenticatedUser user : list) {
            if (user != null) {
                return Optional.of(user);
            }
        }
        return Optional.empty();
    }

    private UserAccount mapUser(ResultSet rs, int rowNum) throws SQLException {
        return new UserAccount(
                rs.getString("id"),
                rs.getString("full_name"),
                rs.getString("email"),
                rs.getString("phone_number"),
                rs.getString("password_hash"),
                rs.getString("role"),
                rs.getInt("is_active") == 1,
                rs.getInt("is_available") == 1,
                rs.getString("created_at"),
                rs.getString("updated_at")
        );
    }
}
