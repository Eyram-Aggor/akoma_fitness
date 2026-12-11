package com.amalitech.akoma.demo;

import com.amalitech.akoma.db.ConnectionProvider;
import com.amalitech.akoma.exception.DataAccessException;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;

/** Finds seed rows by their natural keys, so the demo never relies on generated ids. */
class SeedLookup {

    private static final String STAFF_ID_SQL = "SELECT staff_id FROM staff WHERE full_name = ?";
    private static final String SESSION_ID_SQL = "SELECT cs.class_session_id "
            + "FROM class_session cs "
            + "JOIN class_type ct ON ct.class_type_id = cs.class_type_id "
            + "WHERE ct.name = ? AND cs.starts_at = ?";

    private final ConnectionProvider connectionProvider;

    SeedLookup(ConnectionProvider connectionProvider) {
        this.connectionProvider = connectionProvider;
    }

    long staffId(String fullName) {
        return findId("staff member " + fullName, STAFF_ID_SQL, fullName);
    }

    long sessionId(String className, OffsetDateTime startsAt) {
        return findId(className + " session at " + startsAt, SESSION_ID_SQL, className, startsAt);
    }

    private long findId(String description, String sql, Object... parameters) {
        try (Connection connection = connectionProvider.getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            for (int i = 0; i < parameters.length; i++) {
                statement.setObject(i + 1, parameters[i]);
            }
            try (ResultSet row = statement.executeQuery()) {
                if (!row.next()) {
                    throw new IllegalStateException("Seed data not found: " + description
                            + ". Load sql/02_seed.sql first.");
                }
                return row.getLong(1);
            }
        } catch (SQLException e) {
            throw new DataAccessException("Could not look up " + description, e);
        }
    }
}
