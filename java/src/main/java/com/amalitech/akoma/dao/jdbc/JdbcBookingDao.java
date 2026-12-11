package com.amalitech.akoma.dao.jdbc;

import com.amalitech.akoma.dao.BookingDao;
import com.amalitech.akoma.db.ConnectionProvider;
import com.amalitech.akoma.exception.ClassFullException;
import com.amalitech.akoma.exception.DataAccessException;
import com.amalitech.akoma.model.Booking;
import com.amalitech.akoma.model.BookingStatus;
import com.amalitech.akoma.model.NewBooking;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

/**
 * {@link BookingDao} over JDBC. Every statement is a {@link PreparedStatement}.
 * The capacity rule is enforced by the database trigger; this class only turns
 * its refusal into a {@link ClassFullException}.
 */
public class JdbcBookingDao implements BookingDao {

    private static final String COLUMNS =
            "booking_id, member_id, class_session_id, booked_at, status";
    private static final String INSERT_SQL =
            "INSERT INTO booking (member_id, class_session_id) VALUES (?, ?) RETURNING " + COLUMNS;
    private static final String FIND_BY_ID_SQL =
            "SELECT " + COLUMNS + " FROM booking WHERE booking_id = ?";
    private static final String FIND_BY_MEMBER_SQL =
            "SELECT " + COLUMNS + " FROM booking WHERE member_id = ? ORDER BY booked_at";
    private static final String CANCEL_SQL =
            "UPDATE booking SET status = 'CANCELLED' WHERE booking_id = ? AND status = 'BOOKED'";
    // A rebook reactivates the cancelled row and restarts booked_at (MODEL.md A28).
    private static final String REBOOK_SQL = "UPDATE booking SET status = 'BOOKED', "
            + "booked_at = now() WHERE booking_id = ? AND status = 'CANCELLED'";
    private static final String INSERT_AUDIT_SQL =
            "INSERT INTO booking_audit (booking_id, action, changed_by) VALUES (?, ?, ?)";
    // Raised by the capacity trigger (sql/01_schema.sql, enforce_booking_capacity).
    private static final String CHECK_VIOLATION = "23514";

    private final ConnectionProvider connectionProvider;

    public JdbcBookingDao(ConnectionProvider connectionProvider) {
        this.connectionProvider = connectionProvider;
    }

    @Override
    public Booking create(NewBooking booking, long staffId) {
        String context = "Could not book member " + booking.memberId()
                + " into class session " + booking.classSessionId();
        return inTransaction(context, connection -> {
            Booking created = insertBooking(connection, booking);
            AuditEntry entry = new AuditEntry(created.bookingId(), AuditAction.CREATED, staffId);
            insertAudit(connection, entry);
            return created;
        });
    }

    @Override
    public Optional<Booking> findById(long bookingId) {
        try (Connection connection = connectionProvider.getConnection();
                PreparedStatement statement = connection.prepareStatement(FIND_BY_ID_SQL)) {
            statement.setLong(1, bookingId);
            try (ResultSet row = statement.executeQuery()) {
                return row.next() ? Optional.of(toBooking(row)) : Optional.empty();
            }
        } catch (SQLException e) {
            throw new DataAccessException("Could not read booking " + bookingId, e);
        }
    }

    @Override
    public List<Booking> findByMember(long memberId) {
        try (Connection connection = connectionProvider.getConnection();
                PreparedStatement statement = connection.prepareStatement(FIND_BY_MEMBER_SQL)) {
            statement.setLong(1, memberId);
            try (ResultSet rows = statement.executeQuery()) {
                List<Booking> bookings = new ArrayList<>();
                while (rows.next()) {
                    bookings.add(toBooking(rows));
                }
                return bookings;
            }
        } catch (SQLException e) {
            throw new DataAccessException("Could not read bookings of member " + memberId, e);
        }
    }

    @Override
    public boolean cancel(long bookingId, long staffId) {
        AuditEntry entry = new AuditEntry(bookingId, AuditAction.CANCELLED, staffId);
        return inTransaction("Could not cancel booking " + bookingId,
                connection -> updateAndAudit(connection, CANCEL_SQL, entry));
    }

    @Override
    public boolean rebook(long bookingId, long staffId) {
        AuditEntry entry = new AuditEntry(bookingId, AuditAction.REBOOKED, staffId);
        return inTransaction("Could not rebook booking " + bookingId,
                connection -> updateAndAudit(connection, REBOOK_SQL, entry));
    }

    /** Runs the work in one transaction, so a booking change and its audit row commit together. */
    private <T> T inTransaction(String failureContext, SqlWork<T> work) {
        try (Connection connection = connectionProvider.getConnection()) {
            connection.setAutoCommit(false);
            try {
                T result = work.run(connection);
                connection.commit();
                return result;
            } catch (SQLException e) {
                connection.rollback();
                throw e;
            }
        } catch (SQLException e) {
            throw translate(failureContext, e);
        }
    }

    private Booking insertBooking(Connection connection, NewBooking booking) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(INSERT_SQL)) {
            statement.setLong(1, booking.memberId());
            statement.setLong(2, booking.classSessionId());
            try (ResultSet row = statement.executeQuery()) {
                row.next();
                return toBooking(row);
            }
        }
    }

    private boolean updateAndAudit(Connection connection, String sql, AuditEntry entry)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setLong(1, entry.bookingId());
            if (statement.executeUpdate() == 0) {
                return false;
            }
        }
        insertAudit(connection, entry);
        return true;
    }

    private void insertAudit(Connection connection, AuditEntry entry) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(INSERT_AUDIT_SQL)) {
            statement.setLong(1, entry.bookingId());
            statement.setString(2, entry.action().name());
            statement.setLong(3, entry.staffId());
            statement.executeUpdate();
        }
    }

    private DataAccessException translate(String failureContext, SQLException cause) {
        if (CHECK_VIOLATION.equals(cause.getSQLState())) {
            return new ClassFullException(failureContext + ": the class session is full", cause);
        }
        return new DataAccessException(failureContext, cause);
    }

    private Booking toBooking(ResultSet row) throws SQLException {
        return new Booking(
                row.getLong("booking_id"),
                row.getLong("member_id"),
                row.getLong("class_session_id"),
                row.getObject("booked_at", OffsetDateTime.class),
                BookingStatus.valueOf(row.getString("status")));
    }

    /** The values allowed in {@code booking_audit.action}. */
    private enum AuditAction {
        CREATED,
        CANCELLED,
        REBOOKED
    }

    private record AuditEntry(long bookingId, AuditAction action, long staffId) {
    }

    @FunctionalInterface
    private interface SqlWork<T> {
        T run(Connection connection) throws SQLException;
    }
}
