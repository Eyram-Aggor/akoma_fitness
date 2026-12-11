package com.amalitech.akoma.db;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;

/** Opens a new connection per call through {@link DriverManager}. */
public class DriverManagerConnectionProvider implements ConnectionProvider {

    private final DatabaseConfig config;

    public DriverManagerConnectionProvider(DatabaseConfig config) {
        this.config = config;
    }

    @Override
    public Connection getConnection() throws SQLException {
        return DriverManager.getConnection(config.url(), config.user(), config.password());
    }
}
