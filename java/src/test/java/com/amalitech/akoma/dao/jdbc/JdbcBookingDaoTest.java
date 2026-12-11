package com.amalitech.akoma.dao.jdbc;

import static org.junit.jupiter.api.Assertions.assertAll;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;

import com.amalitech.akoma.exception.ClassFullException;
import com.amalitech.akoma.model.Booking;
import com.amalitech.akoma.model.BookingStatus;
import com.amalitech.akoma.model.NewBooking;
import java.sql.SQLException;
import java.util.List;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/** Runs against the database from sql/01_schema.sql; every test is rolled back. */
class JdbcBookingDaoTest {

    private RollbackConnectionProvider provider;
    private JdbcBookingDao bookingDao;
    private TestData data;
    private long staffId;

    @BeforeEach
    void openTransaction() throws SQLException {
        provider = new RollbackConnectionProvider();
        bookingDao = new JdbcBookingDao(provider);
        data = new TestData(provider.getConnection());
        staffId = data.staff();
    }

    @AfterEach
    void rollBack() throws SQLException {
        provider.close();
    }

    @Test
    void createStoresBookedRowWithCreatedAudit() throws SQLException {
        Booking booking = book(data.member(), data.classSession(1));

        assertAll(
                () -> assertEquals(BookingStatus.BOOKED, booking.status()),
                () -> assertEquals(List.of("CREATED"), data.auditActions(booking.bookingId())));
    }

    @Test
    void findByMemberReturnsTheMembersBookings() throws SQLException {
        long memberId = data.member();
        Booking booking = book(memberId, data.classSession(1));

        assertEquals(List.of(booking), bookingDao.findByMember(memberId));
    }

    @Test
    void cancelMarksBookingCancelledAndAuditsIt() throws SQLException {
        Booking booking = book(data.member(), data.classSession(1));

        bookingDao.cancel(booking.bookingId(), staffId);

        assertAll(
                () -> assertEquals(BookingStatus.CANCELLED, statusOf(booking)),
                () -> assertEquals(List.of("CREATED", "CANCELLED"),
                        data.auditActions(booking.bookingId())));
    }

    @Test
    void cancelReturnsFalseWhenBookingIsAlreadyCancelled() throws SQLException {
        Booking booking = book(data.member(), data.classSession(1));
        bookingDao.cancel(booking.bookingId(), staffId);

        assertFalse(bookingDao.cancel(booking.bookingId(), staffId));
    }

    @Test
    void rebookReactivatesCancelledBookingAndAuditsIt() throws SQLException {
        Booking booking = book(data.member(), data.classSession(1));
        bookingDao.cancel(booking.bookingId(), staffId);

        bookingDao.rebook(booking.bookingId(), staffId);

        assertAll(
                () -> assertEquals(BookingStatus.BOOKED, statusOf(booking)),
                () -> assertEquals(List.of("CREATED", "CANCELLED", "REBOOKED"),
                        data.auditActions(booking.bookingId())));
    }

    @Test
    void createRefusesBookingWhenClassIsFull() throws SQLException {
        long sessionId = data.classSession(1);
        book(data.member(), sessionId);
        long secondMemberId = data.member();

        assertThrows(ClassFullException.class, () -> book(secondMemberId, sessionId));
    }

    @Test
    void rebookRefusesWhenPlaceWasTakenMeanwhile() throws SQLException {
        long sessionId = data.classSession(1);
        Booking first = book(data.member(), sessionId);
        bookingDao.cancel(first.bookingId(), staffId);
        book(data.member(), sessionId);

        assertThrows(ClassFullException.class,
                () -> bookingDao.rebook(first.bookingId(), staffId));
    }

    private Booking book(long memberId, long sessionId) {
        return bookingDao.create(new NewBooking(memberId, sessionId), staffId);
    }

    private BookingStatus statusOf(Booking booking) {
        return bookingDao.findById(booking.bookingId()).orElseThrow().status();
    }
}
