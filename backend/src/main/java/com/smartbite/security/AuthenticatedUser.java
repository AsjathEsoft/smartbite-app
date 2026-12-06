package com.smartbite.security;

public class AuthenticatedUser {

    private final String id;
    private final String fullName;
    private final String email;
    private final String phoneNumber;
    private final String role;
    private final boolean active;
    private final boolean available;

    public AuthenticatedUser(
            String id,
            String fullName,
            String email,
            String phoneNumber,
            String role,
            boolean active,
            boolean available
    ) {
        this.id = id;
        this.fullName = fullName;
        this.email = email;
        this.phoneNumber = phoneNumber;
        this.role = role;
        this.active = active;
        this.available = available;
    }

    public String getId() {
        return id;
    }

    public String getFullName() {
        return fullName;
    }

    public String getEmail() {
        return email;
    }

    public String getPhoneNumber() {
        return phoneNumber;
    }

    public String getRole() {
        return role;
    }

    public boolean isActive() {
        return active;
    }

    public boolean isAvailable() {
        return available;
    }
}
