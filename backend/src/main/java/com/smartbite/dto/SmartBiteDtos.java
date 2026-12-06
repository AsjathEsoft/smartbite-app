package com.smartbite.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;

public final class SmartBiteDtos {

    private SmartBiteDtos() {}

    public record CategoryRequest(
            @NotBlank(message = "Category name is required") @Size(max = 80) String name,
            @Size(max = 300) String description,
            String imageRef,
            Boolean removeImage,
            Boolean isActive
    ) {}

    public record ProductRequest(
            @NotBlank(message = "Category is required") String categoryId,
            @NotBlank(message = "Product name is required") @Size(max = 120) String name,
            @Size(max = 500) String description,
            @NotNull(message = "Price is required") @Min(value = 1, message = "Price must be positive") Long priceCents,
            String imageRef,
            Boolean removeImage,
            Boolean isAvailable,
            Boolean discountEnabled,
            @Min(value = 0, message = "Discount percentage cannot be negative")
            @Max(value = 100, message = "Discount percentage cannot exceed 100")
            Integer discountPercentage,
            String offerStartDate,
            String offerEndDate
    ) {}

    public record AccountStatusRequest(
            @NotNull(message = "Active status is required") Boolean isActive
    ) {}

    public record CreateDeliveryPersonRequest(
            @NotBlank(message = "Full name is required") @Size(min = 2, max = 120) String fullName,
            @NotBlank(message = "Email is required") @jakarta.validation.constraints.Email String email,
            @NotBlank(message = "Phone number is required")
            @Pattern(regexp = "^[0-9+\\-\\s]{7,20}$", message = "Enter a valid phone number")
            String phoneNumber,
            @NotBlank(message = "Initial password is required") @Size(min = 6, max = 128) String initialPassword
    ) {}

    public record UpdateDeliveryPersonRequest(
            @NotBlank(message = "Full name is required") @Size(min = 2, max = 120) String fullName,
            @NotBlank(message = "Phone number is required")
            @Pattern(regexp = "^[0-9+\\-\\s]{7,20}$", message = "Enter a valid phone number")
            String phoneNumber,
            Boolean isActive,
            Boolean isAvailable
    ) {}

    public record AddressRequest(
            @NotBlank(message = "Recipient name is required") @Size(max = 120) String recipientName,
            @NotBlank(message = "Contact number is required")
            @Pattern(regexp = "^[0-9+\\-\\s]{7,20}$", message = "Enter a valid contact number")
            String contactNumber,
            @NotBlank(message = "Street address is required") @Size(max = 250) String streetAddress,
            @NotBlank(message = "City is required") @Size(max = 80) String city,
            @Size(max = 300) String deliveryInstructions,
            Boolean isDefault
    ) {}

    public record CartItemRequest(
            @NotBlank(message = "Product ID is required") String productId,
            @NotNull(message = "Quantity is required") @Min(1) @Max(99) Integer quantity
    ) {}

    public record OrderItemInput(
            @NotBlank String productId,
            @NotNull @Min(1) @Max(99) Integer quantity,
            Long expectedUnitPriceCents
    ) {}

    public record PlaceOrderRequest(
            @NotBlank(message = "Delivery address is required") String addressId,
            @NotBlank(message = "Checkout request ID is required") String checkoutRequestId,
            @NotEmpty(message = "Order must contain at least one item") List<OrderItemInput> items,
            @Size(max = 400) String customerInstructions,
            Boolean confirmPriceChanges
    ) {}

    public record StatusNoteRequest(
            @Size(max = 300) String note
    ) {}

    public record AssignDeliveryRequest(
            @NotBlank(message = "Delivery person ID is required") String deliveryPersonId
    ) {}

    public record ReviewRequest(
            @NotNull(message = "Food rating is required") @Min(1) @Max(5) Integer rating,
            @Size(max = 500) String comment,
            @Min(1) @Max(5) Integer deliveryRating,
            @Size(max = 500) String deliveryComment
    ) {}
}
