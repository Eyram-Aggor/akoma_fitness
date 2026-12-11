package com.amalitech.akoma.db;

/**
 * Connection settings, read from environment variables with defaults that match
 * the Docker command in the project README.
 *
 * @param url      JDBC URL
 * @param user     database user
 * @param password database password
 */
public record DatabaseConfig(String url, String user, String password) {

    private static final String DEFAULT_URL = "jdbc:postgresql://localhost:5432/postgres";
    private static final String DEFAULT_USER = "postgres";
    private static final String DEFAULT_PASSWORD = "lab";

    public static DatabaseConfig fromEnvironment() {
        return new DatabaseConfig(
                envOrDefault("AKOMA_DB_URL", DEFAULT_URL),
                envOrDefault("AKOMA_DB_USER", DEFAULT_USER),
                envOrDefault("AKOMA_DB_PASSWORD", DEFAULT_PASSWORD));
    }

    private static String envOrDefault(String name, String defaultValue) {
        String value = System.getenv(name);
        return value == null || value.isBlank() ? defaultValue : value;
    }
}
