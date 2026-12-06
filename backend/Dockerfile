# Stage 1: Build the SmartBite Spring Boot backend JAR using Maven & Java 21
FROM maven:3.9.9-eclipse-temurin-21 AS build
WORKDIR /workspace

COPY pom.xml .
RUN mvn dependency:go-offline -B

COPY src ./src
RUN mvn clean package -DskipTests -B

# Stage 2: Minimal Java 21 Debian runtime (glibc compatible with sqlite-jdbc)
FROM eclipse-temurin:21-jre
WORKDIR /app

COPY --from=build /workspace/target/smartbite-backend-1.0.0.jar /app/app.jar

# Bundle static catalog food/category photos to seed persistent volume on first boot only
COPY data/uploads/catalog /app/seed-uploads/catalog

ENV PORT=18081
ENV SMARTBITE_DB_PATH=/data/smartbite.db
ENV SMARTBITE_UPLOAD_DIR=/data/uploads
ENV SMARTBITE_SEED_UPLOAD_DIR=/app/seed-uploads

EXPOSE 18081

ENTRYPOINT ["java", "-jar", "/app/app.jar"]
