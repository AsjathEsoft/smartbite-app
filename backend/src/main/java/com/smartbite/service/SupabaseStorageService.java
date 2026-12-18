package com.smartbite.service;

import com.smartbite.exception.ApiException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Arrays;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class SupabaseStorageService {

    private final String supabaseUrl;
    private final String serviceRoleKey;
    private final String bucket;
    private final HttpClient httpClient = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(8))
            .build();

    public SupabaseStorageService(
            @Value("${supabase.url:}") String supabaseUrl,
            @Value("${supabase.service-role-key:}") String serviceRoleKey,
            @Value("${supabase.storage-bucket:catalog}") String bucket
    ) {
        this.supabaseUrl = supabaseUrl == null ? "" : supabaseUrl.replaceAll("/+$", "");
        this.serviceRoleKey = serviceRoleKey == null ? "" : serviceRoleKey;
        this.bucket = bucket == null || bucket.isBlank() ? "catalog" : bucket.trim();
    }

    // Only initialize the app's own catalogue. Never change an existing bucket's visibility.
    @org.springframework.context.event.EventListener(org.springframework.boot.context.event.ApplicationReadyEvent.class)
    public void prepareCatalog() {
        if (supabaseUrl.isBlank() || serviceRoleKey.isBlank() || !"catalog".equals(bucket)) return;
        var log = org.slf4j.LoggerFactory.getLogger(SupabaseStorageService.class);
        try {
            var endpoint = supabaseUrl + "/storage/v1/bucket";
            var check = storageRequest(endpoint + "/catalog").GET().build();
            var response = httpClient.send(check, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() == 200) {
                log.info("Catalog bucket found");
                return;
            }
            if (response.statusCode() != 404 && response.statusCode() != 400) {
                log.warn("Catalog lookup failed with HTTP {}", response.statusCode());
                return;
            }
            String body = """
                    {"id":"catalog","name":"catalog","public":true,"file_size_limit":5242880,
                     "allowed_mime_types":["image/jpeg","image/png","image/webp"]}
                    """;
            var request = storageRequest(endpoint).header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(body)).build();
            var result = httpClient.send(request, HttpResponse.BodyHandlers.discarding());
            log.info("Catalog creation returned HTTP {}", result.statusCode());
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
        } catch (java.io.IOException ex) {
            log.warn("Could not contact catalog storage");
        }
    }

    private HttpRequest.Builder storageRequest(String url) {
        var builder = HttpRequest.newBuilder(URI.create(url)).timeout(Duration.ofSeconds(15))
                .header("apikey", serviceRoleKey);
        if (!serviceRoleKey.startsWith("sb_secret_")) {
            builder.header("Authorization", "Bearer " + serviceRoleKey);
        }
        return builder;
    }

    public String upload(String objectPath, byte[] bytes, String contentType) {
        if (supabaseUrl.isBlank() || serviceRoleKey.isBlank()) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "STORAGE_UNAVAILABLE", "Image storage is not configured.");
        }
        String encodedBucket = encodePath(bucket);
        String encodedPath = encodePath(objectPath);
        URI uploadUri = URI.create(supabaseUrl + "/storage/v1/object/" + encodedBucket + "/" + encodedPath);
        HttpRequest request = storageRequest(uploadUri.toString())
                .header("Content-Type", contentType)
                .header("x-upsert", "true")
                .POST(HttpRequest.BodyPublishers.ofByteArray(bytes))
                .build();
        try {
            HttpResponse<Void> response = httpClient.send(request, HttpResponse.BodyHandlers.discarding());
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "STORAGE_UNAVAILABLE", "Image storage could not save this file.");
            }
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "STORAGE_UNAVAILABLE", "Image storage could not save this file.");
        } catch (java.io.IOException ex) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "STORAGE_UNAVAILABLE", "Image storage could not be reached.");
        }
        return supabaseUrl + "/storage/v1/object/public/" + encodedBucket + "/" + encodedPath;
    }

    private String encodePath(String value) {
        return Arrays.stream(value.split("/"))
                .map(segment -> URLEncoder.encode(segment, StandardCharsets.UTF_8).replace("+", "%20"))
                .collect(Collectors.joining("/"));
    }
}

