package com.smartbite.migration;

import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.ResultSetMetaData;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

public final class SqliteToPostgresMigration {
    private static final List<String> TABLES = List.of(
            "schema_migrations",
            "users",
            "user_sessions",
            "categories",
            "products",
            "addresses",
            "favourites",
            "cart_items",
            "orders",
            "order_items",
            "delivery_assignments",
            "order_status_history",
            "payments",
            "reviews"
    );
    private static final List<String> IMAGE_TABLES = List.of("products", "categories");

    private SqliteToPostgresMigration() {}

    public static void main(String[] args) {
        try {
            migrate();
        } catch (Exception ex) {
            System.err.println("Migration stopped (" + ex.getClass().getSimpleName() + "). No database passwords or connection details were printed.");
            System.exit(1);
        }
    }

    private static void migrate() throws Exception {
        String sqlitePath = required("SMARTBITE_SQLITE_PATH");
        String jdbcUrl = required("SPRING_DATASOURCE_URL");
        String username = required("SPRING_DATASOURCE_USERNAME");
        String password = required("SPRING_DATASOURCE_PASSWORD");
        Path uploadDirectory = Path.of(required("SMARTBITE_UPLOAD_DIR")).toAbsolutePath().normalize();
        String supabaseUrl = required("SUPABASE_URL").replaceAll("/+$", "");
        String serviceKey = required("SUPABASE_SERVICE_ROLE_KEY");
        String bucket = valueOrDefault("SUPABASE_STORAGE_BUCKET", "catalog");

        try (Connection source = DriverManager.getConnection("jdbc:sqlite:" + Path.of(sqlitePath).toAbsolutePath());
             Connection target = DriverManager.getConnection(jdbcUrl, username, password)) {
            ensureTargetIsEmpty(target);
            Map<String, Long> sourceCounts = readCounts(source);
            target.setAutoCommit(false);
            try {
                try (Statement statement = target.createStatement()) {
                    statement.executeUpdate("DELETE FROM schema_migrations");
                }
                for (String table : TABLES) {
                    copyTable(source, target, table);
                }
                int imagesUpdated = uploadAndUpdateImages(target, uploadDirectory, supabaseUrl, serviceKey, bucket);
                Map<String, Long> targetCounts = readCounts(target);
                validateCounts(sourceCounts, targetCounts);
                target.commit();
                System.out.println("PostgreSQL import committed.");
                sourceCounts.forEach((table, count) -> System.out.println(table + ": " + count + " rows"));
                System.out.println("Catalogue image links updated: " + imagesUpdated);
                System.out.println("Foreign-key checks passed through PostgreSQL constraints.");
            } catch (Exception ex) {
                target.rollback();
                throw ex;
            } finally {
                target.setAutoCommit(true);
            }
        }
    }

    private static void ensureTargetIsEmpty(Connection target) throws SQLException {
        Map<String, Long> existing = readCounts(target);
        for (Map.Entry<String, Long> entry : existing.entrySet()) {
            if (!entry.getKey().equals("schema_migrations") && entry.getValue() != 0) {
                throw new IllegalStateException("Target database has existing business records. Import stopped to protect them.");
            }
        }
    }

    private static Map<String, Long> readCounts(Connection connection) throws SQLException {
        Map<String, Long> counts = new LinkedHashMap<>();
        for (String table : TABLES) {
            try (Statement statement = connection.createStatement();
                 ResultSet result = statement.executeQuery("SELECT COUNT(*) FROM " + table)) {
                result.next();
                counts.put(table, result.getLong(1));
            }
        }
        return counts;
    }

    private static void copyTable(Connection source, Connection target, String table) throws SQLException {
        try (Statement sourceStatement = source.createStatement();
             ResultSet rows = sourceStatement.executeQuery("SELECT * FROM " + table)) {
            ResultSetMetaData metadata = rows.getMetaData();
            int columnCount = metadata.getColumnCount();
            List<String> columns = new ArrayList<>();
            for (int index = 1; index <= columnCount; index++) {
                columns.add(metadata.getColumnLabel(index));
            }
            String columnList = columns.stream().map(SqliteToPostgresMigration::quoteIdentifier).collect(Collectors.joining(", "));
            String placeholders = String.join(", ", java.util.Collections.nCopies(columnCount, "?"));
            String insertSql = "INSERT INTO " + quoteIdentifier(table) + " (" + columnList + ") VALUES (" + placeholders + ")";
            try (PreparedStatement insert = target.prepareStatement(insertSql)) {
                int batchSize = 0;
                while (rows.next()) {
                    for (int index = 1; index <= columnCount; index++) {
                        insert.setObject(index, rows.getObject(index));
                    }
                    insert.addBatch();
                    batchSize++;
                    if (batchSize == 500) {
                        insert.executeBatch();
                        batchSize = 0;
                    }
                }
                if (batchSize > 0) insert.executeBatch();
            }
        }
    }

    private static int uploadAndUpdateImages(
            Connection target, Path uploadDirectory, String supabaseUrl, String serviceKey, String bucket
    ) throws Exception {
        HttpClient client = HttpClient.newBuilder().build();
        int updated = 0;
        for (String table : IMAGE_TABLES) {
            List<String[]> records = new ArrayList<>();
            try (Statement statement = target.createStatement();
                 ResultSet rows = statement.executeQuery("SELECT id, image_ref FROM " + table + " WHERE image_ref IS NOT NULL")) {
                while (rows.next()) records.add(new String[]{rows.getString("id"), rows.getString("image_ref")});
            }
            for (String[] record : records) {
                String oldRef = record[1];
                if (oldRef.startsWith("http://") || oldRef.startsWith("https://")) continue;
                String objectPath = resolveObjectPath(oldRef);
                if (objectPath == null) continue;
                Path image = uploadDirectory.resolve(objectPath).normalize();
                if (!image.startsWith(uploadDirectory) || !Files.isRegularFile(image)) {
                    throw new IOException("A referenced catalogue image is missing from the upload backup.");
                }
                String contentType = contentType(image);
                String encodedBucket = encodePath(bucket);
                String encodedPath = encodePath(objectPath);
                URI uploadUri = URI.create(supabaseUrl + "/storage/v1/object/" + encodedBucket + "/" + encodedPath);
                HttpRequest request = HttpRequest.newBuilder(uploadUri)
                        .timeout(java.time.Duration.ofSeconds(30))
                        .header("Authorization", "Bearer " + serviceKey)
                        .header("apikey", serviceKey)
                        .header("Content-Type", contentType)
                        .header("x-upsert", "true")
                        .POST(HttpRequest.BodyPublishers.ofByteArray(Files.readAllBytes(image)))
                        .build();
                HttpResponse<Void> response = client.send(request, HttpResponse.BodyHandlers.discarding());
                if (response.statusCode() < 200 || response.statusCode() >= 300) {
                    throw new IOException("Supabase Storage rejected a catalogue image.");
                }
                String publicUrl = supabaseUrl + "/storage/v1/object/public/" + encodedBucket + "/" + encodedPath;
                try (PreparedStatement update = target.prepareStatement("UPDATE " + table + " SET image_ref = ? WHERE id = ?")) {
                    update.setString(1, publicUrl);
                    update.setString(2, record[0]);
                    update.executeUpdate();
                }
                updated++;
            }
        }
        return updated;
    }

    private static String resolveObjectPath(String reference) {
        String value = reference.trim();
        int marker = value.indexOf("/uploads/");
        if (marker >= 0) value = value.substring(marker + "/uploads/".length());
        else if (value.startsWith("uploads/")) value = value.substring("uploads/".length());
        else while (value.startsWith("/")) value = value.substring(1);
        if (value.isBlank() || value.contains("..") || value.contains("\\")) return null;
        Path path = Path.of(value).normalize();
        if (path.isAbsolute()) return null;
        return path.toString().replace('\\', '/');
    }

    private static String contentType(Path image) {
        String name = image.getFileName().toString().toLowerCase();
        if (name.endsWith(".png")) return "image/png";
        if (name.endsWith(".webp")) return "image/webp";
        return "image/jpeg";
    }

    private static String encodePath(String value) {
        return Arrays.stream(value.split("/"))
                .map(segment -> URLEncoder.encode(segment, StandardCharsets.UTF_8).replace("+", "%20"))
                .collect(Collectors.joining("/"));
    }

    private static String quoteIdentifier(String value) {
        return "\"" + value.replace("\"", "\"\"") + "\"";
    }

    private static void validateCounts(Map<String, Long> sourceCounts, Map<String, Long> targetCounts) {
        for (String table : TABLES) {
            if (!sourceCounts.get(table).equals(targetCounts.get(table))) {
                throw new IllegalStateException("Row-count validation failed for " + table + ".");
            }
        }
    }

    private static String required(String name) {
        String value = System.getenv(name);
        if (value == null || value.isBlank()) throw new IllegalStateException("Required configuration is missing: " + name);
        return value.trim();
    }

    private static String valueOrDefault(String name, String fallback) {
        String value = System.getenv(name);
        return value == null || value.isBlank() ? fallback : value.trim();
    }
}
