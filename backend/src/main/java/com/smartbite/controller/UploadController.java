package com.smartbite.controller;

import com.smartbite.service.CatalogService;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import org.springframework.core.io.FileSystemResource;
import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/uploads")
public class UploadController {

    private final CatalogService catalogService;

    public UploadController(CatalogService catalogService) {
        this.catalogService = catalogService;
    }

    @GetMapping("/{filename:.+}")
    public ResponseEntity<Resource> serveRootImage(@PathVariable String filename) throws IOException {
        return buildImageResponse(catalogService.resolveUploadedImage(null, filename));
    }

    @GetMapping("/{folder}/{filename:.+}")
    public ResponseEntity<Resource> serveFolderImage(
            @PathVariable String folder,
            @PathVariable String filename
    ) throws IOException {
        return buildImageResponse(catalogService.resolveUploadedImage(folder, filename));
    }

    private ResponseEntity<Resource> buildImageResponse(Path file) throws IOException {
        if (!Files.exists(file) || !Files.isRegularFile(file)) {
            return ResponseEntity.notFound().build();
        }
        String contentType = Files.probeContentType(file);
        MediaType mediaType = contentType != null
                ? MediaType.parseMediaType(contentType)
                : MediaType.IMAGE_JPEG;
        return ResponseEntity.ok()
                .cacheControl(CacheControl.noCache())
                .contentType(mediaType)
                .body(new FileSystemResource(file));
    }
}
