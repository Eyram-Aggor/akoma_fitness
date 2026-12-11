package com.amalitech.akoma.db;

import java.util.List;

/**
 * Connection settings, read from environment variables with defaults that match
 * the Docker command in the project README.
 *
 * @param url      JDBC URL
 * @param user     database user
 * @param password database password
 */
public record DatabaseConfig(String url, String user, String password) {

    private static final String DEFAULT_URL = "jdbc:postgresql://localhost:5432/akoma";
    private static final String DEFAULT_USER = "postgres";
    // Dev-only: the password of the local lab container, never of a real database.
    private static final String DEFAULT_PASSWORD = "lab";
    private static final List<String> LOCAL_URL_PREFIXES =
            List.of("jdbc:postgresql://localhost", "jdbc:postgresql://127.0.0.1");

    /**
     * Reads the settings from the environment.
     *
     * @throws IllegalStateException if the dev-only default password would be sent
     *         to a database that is not on this machine
     */
    public static DatabaseConfig fromEnvironment() {
        String url = envOrDefault("AKOMA_DB_URL", DEFAULT_URL);
        String password = envOrDefault("AKOMA_DB_PASSWORD", DEFAULT_PASSWORD);
        if (DEFAULT_PASSWORD.equals(password) && !isLocal(url)) {
            throw new IllegalStateException(
                    "Set AKOMA_DB_PASSWORD: the default password is for a local database only, not "
                            + url);
        }
        return new DatabaseConfig(url, envOrDefault("AKOMA_DB_USER", DEFAULT_USER), password);
    }

    private static boolean isLocal(String url) {
        return LOCAL_URL_PREFIXES.stream().anyMatch(url::startsWith);
    }

    private static String envOrDefault(String name, String defaultValue) {
        String value = System.getenv(name);
        return value == null || value.isBlank() ? defaultValue : value;
    }
}
