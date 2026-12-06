package com.smartbite.util;

import java.time.LocalDate;
import java.time.ZoneId;
import java.time.format.DateTimeParseException;
import java.util.Map;

/**
 * Single authoritative price and discount calculator for SmartBite.
 * Uses integer LKR minor units (cents) and Asia/Colombo date rules.
 */
public final class PriceCalculator {

    private static final ZoneId COLOMBO_ZONE = ZoneId.of("Asia/Colombo");

    private PriceCalculator() {}

    public record PriceInfo(
            long originalPriceCents,
            boolean discountEnabled,
            int discountPercentage,
            String offerStartDate,
            String offerEndDate,
            boolean offerActive,
            long discountAmountCents,
            long effectivePriceCents
    ) {}

    public static PriceInfo calculate(
            long originalPriceCents,
            boolean discountEnabled,
            int discountPercentage,
            String offerStartDate,
            String offerEndDate
    ) {
        if (!discountEnabled || discountPercentage <= 0 || discountPercentage > 100) {
            return new PriceInfo(
                    originalPriceCents,
                    discountEnabled,
                    Math.max(0, Math.min(100, discountPercentage)),
                    offerStartDate,
                    offerEndDate,
                    false,
                    0L,
                    originalPriceCents
            );
        }

        LocalDate today = LocalDate.now(COLOMBO_ZONE);
        if (offerStartDate != null && !offerStartDate.isBlank()) {
            LocalDate start = parseDateOrNull(offerStartDate);
            if (start != null && today.isBefore(start)) {
                return new PriceInfo(
                        originalPriceCents, true, discountPercentage,
                        offerStartDate, offerEndDate, false, 0L, originalPriceCents
                );
            }
        }
        if (offerEndDate != null && !offerEndDate.isBlank()) {
            LocalDate end = parseDateOrNull(offerEndDate);
            if (end != null && today.isAfter(end)) {
                return new PriceInfo(
                        originalPriceCents, true, discountPercentage,
                        offerStartDate, offerEndDate, false, 0L, originalPriceCents
                );
            }
        }

        long discountAmount = Math.round(originalPriceCents * (discountPercentage / 100.0));
        long effectivePrice = Math.max(0L, originalPriceCents - discountAmount);
        return new PriceInfo(
                originalPriceCents,
                true,
                discountPercentage,
                offerStartDate,
                offerEndDate,
                true,
                discountAmount,
                effectivePrice
        );
    }

    public static void attachPricingFields(Map<String, Object> target, PriceInfo info) {
        target.put("price_cents", info.originalPriceCents());
        target.put("original_price_cents", info.originalPriceCents());
        target.put("discount_enabled", info.discountEnabled());
        target.put("discount_percentage", info.discountPercentage());
        target.put("offer_start_date", info.offerStartDate());
        target.put("offer_end_date", info.offerEndDate());
        target.put("offer_active", info.offerActive());
        target.put("discount_amount_cents", info.discountAmountCents());
        target.put("effective_price_cents", info.effectivePriceCents());
    }

    public static LocalDate parseDateOrNull(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            return LocalDate.parse(value.trim());
        } catch (DateTimeParseException ex) {
            return null;
        }
    }
}
