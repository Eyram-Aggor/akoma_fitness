package com.amalitech.akoma.dao.jdbc;

import com.amalitech.akoma.db.ConnectionProvider;
import com.amalitech.akoma.db.DatabaseConfig;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Proxy;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.Set;

/**
 * Hands every DAO call the same connection, inside one transaction that is rolled
 * back on {@link #close()}. The DAOs' own close, commit and rollback calls are
 * ignored, so a test never leaves rows behind and needs no seed data.
 */
final class RollbackConnectionProvider implements ConnectionProvider, AutoCloseable {

    private static final Set<String> IGNORED_METHODS =
            Set.of("close", "commit", "rollback", "setAutoCommit");

    private final Connection connection;
    private final Connection shared;

    RollbackConnectionProvider() throws SQLException {
        DatabaseConfig config = DatabaseConfig.fromEnvironment();
        connection = DriverManager.getConnection(config.url(), config.user(), config.password());
        connection.setAutoCommit(false);
        shared = (Connection) Proxy.newProxyInstance(
                Connection.class.getClassLoader(),
                new Class<?>[] {Connection.class},
                (proxy, method, args) -> {
                    if (IGNORED_METHODS.contains(method.getName())) {
                        return null;
                    }
                    try {
                        return method.invoke(connection, args);
                    } catch (InvocationTargetException e) {
                        throw e.getCause();
                    }
                });
    }

    @Override
    public Connection getConnection() {
        return shared;
    }

    @Override
    public void close() throws SQLException {
        connection.rollback();
        connection.close();
    }
}
