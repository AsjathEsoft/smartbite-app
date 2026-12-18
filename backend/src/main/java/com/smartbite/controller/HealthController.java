package com.smartbite.controller;

import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.format.DateTimeFormatter;
import java.util.LinkedHashMap;
import java.util.Map;
import org.springframework.dao.DataAccessException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
public class HealthController {

    private static final ZoneId COLOMBO_ZONE = ZoneId.of("Asia/Colombo");
    private final JdbcTemplate jdbcTemplate;

    public HealthController(JdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    @GetMapping("/health")
    public ResponseEntity<Map<String, Object>> checkHealth() {
        String today = ZonedDateTime.now(COLOMBO_ZONE).format(DateTimeFormatter.ISO_LOCAL_DATE);
        Map<String, Object> response = new LinkedHashMap<>();
        response.put("service", "smartbite-backend");
        response.put("timezone", "Asia/Colombo");
        response.put("currency", "LKR");
        response.put("colombo_date", today);
        try {
            String version = jdbcTemplate.queryForObject("SELECT version()", String.class);
            if (version == null || !version.toLowerCase().contains("postgresql")) {
                response.put("status", "DOWN");
                response.put("database", "postgresql-unavailable");
                return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(response);
            }
            jdbcTemplate.queryForObject("SELECT 1", Integer.class);
            response.put("status", "UP");
            response.put("database", "postgresql-connected");
            return ResponseEntity.ok(response);
        } catch (DataAccessException ex) {
            Throwable cause = ex.getMostSpecificCause();
            String reason = String.valueOf(cause.getMessage()).toLowerCase();
            String code = reason.contains("tenant") ? "check session pooler host"
                    : reason.contains("password") ? "check database credentials"
                    : reason.contains("timeout") ? "connection timeout"
                    : cause.getClass().getSimpleName();
            org.slf4j.LoggerFactory.getLogger(HealthController.class).warn("Database unavailable: {}", code);
            response.put("status", "DOWN");
            response.put("database", "postgresql-unavailable");
            return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(response);
        }
    }
}
