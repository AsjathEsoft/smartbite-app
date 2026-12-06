package com.smartbite.service;

import com.smartbite.dto.SmartBiteDtos.CategoryRequest;
import com.smartbite.dto.SmartBiteDtos.ProductRequest;
import com.smartbite.exception.ApiException;
import com.smartbite.repository.CatalogRepository;
import com.smartbite.util.PriceCalculator;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.util.stream.Stream;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

@Service
public class CatalogService {

    private static final Set<String> ALLOWED_EXTENSIONS = Set.of("jpg", "jpeg", "png", "webp");
    private static final Set<String> ALLOWED_FOLDERS = Set.of("catalog", "products", "categories");
    private static final long MAX_IMAGE_BYTES = 5 * 1024 * 1024;

    private final CatalogRepository catalogRepository;
    private final Path uploadDir;

    public CatalogService(
            CatalogRepository catalogRepository,
            @Value("${app.upload.dir:./data/uploads}") String uploadDir,
            @Value("${app.upload.seed-dir:}") String seedUploadDir
    ) throws IOException {
        this.catalogRepository = catalogRepository;
        this.uploadDir = Paths.get(uploadDir).toAbsolutePath().normalize();
        Files.createDirectories(this.uploadDir);
        Files.createDirectories(this.uploadDir.resolve("products"));
        Files.createDirectories(this.uploadDir.resolve("categories"));
        Files.createDirectories(this.uploadDir.resolve("catalog"));
        copyMissingSeedCatalogImages(seedUploadDir);
    }

    /**
     * Copies bundled catalog food/category photographs into the persistent upload volume
     * only if missing, preserving any previously uploaded or replaced images across restarts.
     */
    private void copyMissingSeedCatalogImages(String seedUploadDir) throws IOException {
        if (seedUploadDir == null || seedUploadDir.isBlank()) {
            return;
        }
        Path seedCatalog = Paths.get(seedUploadDir).toAbsolutePath().normalize().resolve("catalog");
        if (!Files.isDirectory(seedCatalog)) {
            return;
        }
        Path targetCatalog = this.uploadDir.resolve("catalog");
        try (Stream<Path> files = Files.list(seedCatalog)) {
            for (Path src : files.toList()) {
                if (Files.isRegularFile(src)) {
                    Path dst = targetCatalog.resolve(src.getFileName());
                    if (!Files.exists(dst)) {
                        Files.copy(src, dst, StandardCopyOption.COPY_ATTRIBUTES);
                    }
                }
            }
        }
    }

    public List<Map<String, Object>> listCategories(boolean activeOnly) {
        return catalogRepository.findCategories(activeOnly);
    }

    @Transactional
    public Map<String, Object> createCategory(CategoryRequest req) {
        String id = "cat-" + UUID.randomUUID().toString().substring(0, 8);
        String now = Instant.now().toString();
        boolean active = req.isActive() == null || req.isActive();
        catalogRepository.insertCategory(
                id,
                req.name().trim(),
                req.description() != null ? req.description().trim() : "",
                cleanOptional(req.imageRef()),
                active,
                now
        );
        return catalogRepository.findCategoryById(id)
                .orElseThrow(() -> ApiException.notFound("Category not found."));
    }

    @Transactional
    public Map<String, Object> updateCategory(String id, CategoryRequest req) {
        Map<String, Object> existing = catalogRepository.findCategoryById(id)
                .orElseThrow(() -> ApiException.notFound("Category not found."));
        boolean active = req.isActive() != null ? req.isActive() : (Boolean) existing.get("is_active");
        String imageRef = resolveUpdatedImageRef(
                (String) existing.get("image_ref"),
                req.imageRef(),
                req.removeImage()
        );
        catalogRepository.updateCategory(
                id,
                req.name().trim(),
                req.description() != null ? req.description().trim() : "",
                imageRef,
                active
        );
        return catalogRepository.findCategoryById(id)
                .orElseThrow(() -> ApiException.notFound("Category not found."));
    }

    @Transactional
    public void deleteCategory(String id) {
        catalogRepository.findCategoryById(id)
                .orElseThrow(() -> ApiException.notFound("Category not found."));
        if (catalogRepository.countProductsInCategory(id) > 0) {
            throw ApiException.conflict(
                    "CATEGORY_IN_USE",
                    "Cannot delete a category that still contains products. Deactivate it instead."
            );
        }
        catalogRepository.deleteCategory(id);
    }

    public List<Map<String, Object>> listProducts(boolean availableOnly, String categoryId, String search) {
        List<Map<String, Object>> all = catalogRepository.findProducts(availableOnly);
        List<Map<String, Object>> filtered = new ArrayList<>();
        String q = search != null ? search.trim().toLowerCase() : "";

        for (Map<String, Object> product : all) {
            if (categoryId != null && !categoryId.isBlank()) {
                if (!categoryId.equals(product.get("category_id"))) {
                    continue;
                }
            }
            if (!q.isEmpty()) {
                String name = String.valueOf(product.get("name")).toLowerCase();
                String desc = String.valueOf(product.get("description")).toLowerCase();
                if (!name.contains(q) && !desc.contains(q)) {
                    continue;
                }
            }
            filtered.add(product);
        }
        return filtered;
    }

    public Map<String, Object> getProduct(String id) {
        return catalogRepository.findProductById(id)
                .orElseThrow(() -> ApiException.notFound("Product not found."));
    }

    @Transactional
    public Map<String, Object> createProduct(ProductRequest req) {
        catalogRepository.findCategoryById(req.categoryId())
                .orElseThrow(() -> ApiException.validation("Selected category does not exist."));
        boolean discEnabled = Boolean.TRUE.equals(req.discountEnabled());
        int discPct = req.discountPercentage() != null ? req.discountPercentage() : 0;
        String startDate = cleanOptional(req.offerStartDate());
        String endDate = cleanOptional(req.offerEndDate());
        validateDiscountFields(discEnabled, discPct, startDate, endDate);

        String id = "prod-" + UUID.randomUUID().toString().substring(0, 8);
        String now = Instant.now().toString();
        boolean available = req.isAvailable() == null || req.isAvailable();
        catalogRepository.insertProduct(
                id,
                req.categoryId().trim(),
                req.name().trim(),
                req.description() != null ? req.description().trim() : "",
                req.priceCents(),
                cleanOptional(req.imageRef()),
                available,
                discEnabled,
                discEnabled ? discPct : 0,
                discEnabled ? startDate : null,
                discEnabled ? endDate : null,
                now
        );
        return getProduct(id);
    }

    @Transactional
    public Map<String, Object> updateProduct(String id, ProductRequest req) {
        Map<String, Object> existing = getProduct(id);
        catalogRepository.findCategoryById(req.categoryId())
                .orElseThrow(() -> ApiException.validation("Selected category does not exist."));

        boolean discEnabled = req.discountEnabled() != null
                ? req.discountEnabled()
                : Boolean.TRUE.equals(existing.get("discount_enabled"));
        int discPct = req.discountPercentage() != null
                ? req.discountPercentage()
                : ((Number) existing.getOrDefault("discount_percentage", 0)).intValue();
        String startDate = req.offerStartDate() != null
                ? cleanOptional(req.offerStartDate())
                : (String) existing.get("offer_start_date");
        String endDate = req.offerEndDate() != null
                ? cleanOptional(req.offerEndDate())
                : (String) existing.get("offer_end_date");
        validateDiscountFields(discEnabled, discPct, startDate, endDate);

        String now = Instant.now().toString();
        boolean available = req.isAvailable() != null ? req.isAvailable() : (Boolean) existing.get("is_available");
        String imageRef = resolveUpdatedImageRef(
                (String) existing.get("image_ref"),
                req.imageRef(),
                req.removeImage()
        );
        catalogRepository.updateProduct(
                id,
                req.categoryId().trim(),
                req.name().trim(),
                req.description() != null ? req.description().trim() : "",
                req.priceCents(),
                imageRef,
                available,
                discEnabled,
                discEnabled ? discPct : 0,
                discEnabled ? startDate : null,
                discEnabled ? endDate : null,
                now
        );
        return getProduct(id);
    }

    @Transactional
    public Map<String, Object> deleteOrDeactivateProduct(String id) {
        Map<String, Object> existing = getProduct(id);
        if (catalogRepository.countOrderReferencesForProduct(id) > 0) {
            catalogRepository.updateProduct(
                    id,
                    String.valueOf(existing.get("category_id")),
                    String.valueOf(existing.get("name")),
                    String.valueOf(existing.get("description")),
                    ((Number) existing.get("price_cents")).longValue(),
                    (String) existing.get("image_ref"),
                    false,
                    Boolean.TRUE.equals(existing.get("discount_enabled")),
                    ((Number) existing.getOrDefault("discount_percentage", 0)).intValue(),
                    (String) existing.get("offer_start_date"),
                    (String) existing.get("offer_end_date"),
                    Instant.now().toString()
            );
            return Map.of("deleted", false, "deactivated", true, "id", id);
        }
        catalogRepository.deleteProduct(id);
        return Map.of("deleted", true, "deactivated", false, "id", id);
    }

    public String saveUploadedImage(MultipartFile file, String type) {
        if (file == null || file.isEmpty()) {
            throw ApiException.validation("Image file is required.");
        }
        if (file.getSize() > MAX_IMAGE_BYTES) {
            throw ApiException.validation("Image size must not exceed 5 MB.");
        }
        String original = file.getOriginalFilename() != null ? file.getOriginalFilename() : "";
        String ext = "";
        int dot = original.lastIndexOf('.');
        if (dot >= 0 && dot < original.length() - 1) {
            ext = original.substring(dot + 1).toLowerCase();
        }
        if (!ALLOWED_EXTENSIONS.contains(ext)) {
            throw ApiException.validation("Only PNG, JPG, JPEG, and WEBP images are supported.");
        }

        boolean isCategory = "category".equalsIgnoreCase(type);
        String folder = isCategory ? "categories" : "products";
        String prefix = isCategory ? "cat_" : "prod_";
        String safeName = prefix + UUID.randomUUID() + "." + ext;
        Path folderPath = uploadDir.resolve(folder).normalize();
        Path target = folderPath.resolve(safeName).normalize();
        if (!target.startsWith(uploadDir)) {
            throw ApiException.badRequest("Invalid image path.");
        }
        try {
            Files.createDirectories(folderPath);
            Files.copy(file.getInputStream(), target);
            return "/api/v1/uploads/" + folder + "/" + safeName;
        } catch (IOException ex) {
            throw ApiException.badRequest("Failed to store uploaded image.");
        }
    }

    public Path resolveUploadedImage(String folder, String filename) {
        if (filename == null || filename.isBlank()
                || filename.contains("..") || filename.contains("/") || filename.contains("\\")) {
            throw ApiException.badRequest("Invalid filename.");
        }
        Path target;
        if (folder != null && !folder.isBlank()) {
            String cleanFolder = folder.trim().toLowerCase();
            if (!ALLOWED_FOLDERS.contains(cleanFolder)) {
                throw ApiException.badRequest("Invalid image folder.");
            }
            target = uploadDir.resolve(cleanFolder).resolve(filename).normalize();
        } else {
            target = uploadDir.resolve(filename).normalize();
        }
        if (!target.startsWith(uploadDir)) {
            throw ApiException.badRequest("Invalid image path.");
        }
        return target;
    }

    private void validateDiscountFields(
            boolean discountEnabled, int discountPercentage, String startDate, String endDate
    ) {
        if (discountPercentage < 0 || discountPercentage > 100) {
            throw ApiException.validation("Discount percentage must be between 0 and 100.");
        }
        if (discountEnabled && discountPercentage == 0) {
            throw ApiException.validation("Enter a discount percentage greater than 0 when discount is enabled.");
        }
        LocalDate start = null;
        LocalDate end = null;
        if (startDate != null) {
            start = PriceCalculator.parseDateOrNull(startDate);
            if (start == null) {
                throw ApiException.validation("Offer start date must use YYYY-MM-DD format.");
            }
        }
        if (endDate != null) {
            end = PriceCalculator.parseDateOrNull(endDate);
            if (end == null) {
                throw ApiException.validation("Offer end date must use YYYY-MM-DD format.");
            }
        }
        if (start != null && end != null && end.isBefore(start)) {
            throw ApiException.validation("Offer end date cannot be earlier than offer start date.");
        }
    }

    private String resolveUpdatedImageRef(String existingRef, String newRef, Boolean removeImage) {
        if (Boolean.TRUE.equals(removeImage)) {
            return null;
        }
        String cleaned = cleanOptional(newRef);
        if (cleaned != null) {
            return cleaned;
        }
        return existingRef;
    }

    private String cleanOptional(String s) {
        return (s != null && !s.isBlank()) ? s.trim() : null;
    }
}
