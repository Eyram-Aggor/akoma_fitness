package com.amalitech.akoma.dao.jdbc;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/** Inserts the rows a test needs and reads back what the DAOs wrote. */
final class TestData {

    private static final String STAFF_SQL =
            "INSERT INTO staff (full_name, role) VALUES (?, 'FRONT_DESK') RETURNING staff_id";
    private static final String MEMBER_SQL =
            "INSERT INTO member (full_name, email) VALUES (?, ?) RETURNING member_id";
    private static final String CLASS_TYPE_SQL =
            "INSERT INTO class_type (name) VALUES (?) RETURNING class_type_id";
    private static final String TRAINER_SQL =
            "INSERT INTO trainer (full_name) VALUES (?) RETURNING trainer_id";
    private static final String CLASS_SESSION_SQL =
            "INSERT INTO class_session (class_type_id, trainer_id, starts_at, capacity) "
                    + "VALUES (?, ?, now(), ?) RETURNING class_session_id";
    private static final String AUDIT_ACTIONS_SQL =
            "SELECT action FROM booking_audit WHERE booking_id = ? ORDER BY booking_audit_id";

    private final Connection connection;

    TestData(Connection connection) {
        this.connection = connection;
    }

    long staff() throws SQLException {
        return insertReturningId(STAFF_SQL, "Test Desk");
    }

    long member() throws SQLException {
        return insertReturningId(MEMBER_SQL, "Test Member", uniqueText() + "@example.com");
    }

    long classSession(int capacity) throws SQLException {
        long classTypeId = insertReturningId(CLASS_TYPE_SQL, "Test " + uniqueText());
        long trainerId = insertReturningId(TRAINER_SQL, "Test Trainer");
        return insertReturningId(CLASS_SESSION_SQL, classTypeId, trainerId, capacity);
    }

    List<String> auditActions(long bookingId) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(AUDIT_ACTIONS_SQL)) {
            statement.setLong(1, bookingId);
            try (ResultSet rows = statement.executeQuery()) {
                List<String> actions = new ArrayList<>();
                while (rows.next()) {
                    actions.add(rows.getString("action"));
                }
                return actions;
            }
        }
    }

    private long insertReturningId(String sql, Object... parameters) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            for (int i = 0; i < parameters.length; i++) {
                statement.setObject(i + 1, parameters[i]);
            }
            try (ResultSet row = statement.executeQuery()) {
                if (!row.next()) {
                    throw new SQLException("INSERT ... RETURNING returned no row: " + sql);
                }
                return row.getLong(1);
            }
        }
    }

    private static String uniqueText() {
        return UUID.randomUUID().toString();
    }
}
