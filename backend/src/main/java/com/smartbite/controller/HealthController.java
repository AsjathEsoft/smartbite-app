package com.smartbite.controller;

import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.format.DateTimeFormatter;
import java.util.LinkedHashMap;
import java.util.Map;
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
    public Map<String, Object> checkHealth() {
        Integer dbCheck = jdbcTemplate.queryForObject("SELECT 1", Integer.class);
        String dbStatus = (dbCheck != null && dbCheck == 1) ? "sqlite-connected" : "sqlite-error";
        String today = ZonedDateTime.now(COLOMBO_ZONE).format(DateTimeFormatter.ISO_LOCAL_DATE);

        Map<String, Object> response = new LinkedHashMap<>();
        response.put("status", "UP");
        response.put("service", "smartbite-backend");
        response.put("database", dbStatus);
        response.put("timezone", "Asia/Colombo");
        response.put("currency", "LKR");
        response.put("colombo_date", today);
        return response;
    }
}
