package com.smartbite.service;

import com.smartbite.dto.SmartBiteDtos.AddressRequest;
import com.smartbite.dto.SmartBiteDtos.CartItemRequest;
import com.smartbite.exception.ApiException;
import com.smartbite.repository.CatalogRepository;
import com.smartbite.repository.CustomerDataRepository;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class CustomerService {

    private final CustomerDataRepository customerRepo;
    private final CatalogRepository catalogRepo;

    public CustomerService(CustomerDataRepository customerRepo, CatalogRepository catalogRepo) {
        this.customerRepo = customerRepo;
        this.catalogRepo = catalogRepo;
    }

    // --- Addresses ---
    public List<Map<String, Object>> listAddresses(String customerId) {
        return customerRepo.findAddressesByCustomer(customerId);
    }

    @Transactional
    public Map<String, Object> createAddress(String customerId, AddressRequest req) {
        String id = "addr-" + UUID.randomUUID().toString().substring(0, 8);
        String now = Instant.now().toString();
        boolean isDefault = Boolean.TRUE.equals(req.isDefault())
                || customerRepo.findAddressesByCustomer(customerId).isEmpty();
        if (isDefault) {
            customerRepo.clearDefaultAddress(customerId);
        }
        customerRepo.insertAddress(
                id, customerId, req.recipientName().trim(), req.contactNumber().trim(),
                req.streetAddress().trim(), req.city().trim(),
                req.deliveryInstructions() != null ? req.deliveryInstructions().trim() : null,
                isDefault, now
        );
        return customerRepo.findAddressByIdAndCustomer(id, customerId)
                .orElseThrow(() -> ApiException.notFound("Address not found."));
    }

    @Transactional
    public Map<String, Object> updateAddress(String customerId, String id, AddressRequest req) {
        Map<String, Object> existing = customerRepo.findAddressByIdAndCustomer(id, customerId)
                .orElseThrow(() -> ApiException.notFound("Address not found."));
        boolean isDefault = req.isDefault() != null ? req.isDefault() : (Boolean) existing.get("is_default");
        if (isDefault) {
            customerRepo.clearDefaultAddress(customerId);
        }
        customerRepo.updateAddress(
                id, customerId, req.recipientName().trim(), req.contactNumber().trim(),
                req.streetAddress().trim(), req.city().trim(),
                req.deliveryInstructions() != null ? req.deliveryInstructions().trim() : null,
                isDefault, Instant.now().toString()
        );
        return customerRepo.findAddressByIdAndCustomer(id, customerId)
                .orElseThrow(() -> ApiException.notFound("Address not found."));
    }

    @Transactional
    public void deleteAddress(String customerId, String id) {
        customerRepo.findAddressByIdAndCustomer(id, customerId)
                .orElseThrow(() -> ApiException.notFound("Address not found."));
        customerRepo.deleteAddress(id, customerId);
    }

    // --- Favourites ---
    public List<Map<String, Object>> listFavourites(String customerId) {
        return customerRepo.findFavouritesByCustomer(customerId);
    }

    @Transactional
    public void addFavourite(String customerId, String productId) {
        catalogRepo.findProductById(productId)
                .orElseThrow(() -> ApiException.notFound("Product not found."));
        customerRepo.addFavourite(UUID.randomUUID().toString(), customerId, productId, Instant.now().toString());
    }

    @Transactional
    public void removeFavourite(String customerId, String productId) {
        customerRepo.removeFavourite(customerId, productId);
    }

    // --- Server Cart ---
    public List<Map<String, Object>> listCart(String customerId) {
        return customerRepo.findCartByCustomer(customerId);
    }

    @Transactional
    public List<Map<String, Object>> upsertCartItem(String customerId, CartItemRequest req) {
        Map<String, Object> product = catalogRepo.findProductById(req.productId())
                .orElseThrow(() -> ApiException.notFound("Product not found."));
        if (!Boolean.TRUE.equals(product.get("is_available"))) {
            throw ApiException.validation("This product is currently unavailable.");
        }
        customerRepo.upsertCartItem(
                UUID.randomUUID().toString(), customerId, req.productId(), req.quantity(), Instant.now().toString()
        );
        return customerRepo.findCartByCustomer(customerId);
    }

    @Transactional
    public void removeCartItem(String customerId, String productId) {
        customerRepo.deleteCartItem(customerId, productId);
    }

    @Transactional
    public void clearCart(String customerId) {
        customerRepo.clearCart(customerId);
    }
}
