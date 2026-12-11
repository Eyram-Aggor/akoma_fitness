package com.amalitech.akoma.demo;

import com.amalitech.akoma.dao.BookingDao;
import com.amalitech.akoma.dao.MemberDao;
import com.amalitech.akoma.dao.jdbc.JdbcBookingDao;
import com.amalitech.akoma.dao.jdbc.JdbcMemberDao;
import com.amalitech.akoma.db.ConnectionProvider;
import com.amalitech.akoma.db.DatabaseConfig;
import com.amalitech.akoma.db.DriverManagerConnectionProvider;
import com.amalitech.akoma.exception.ClassFullException;
import com.amalitech.akoma.exception.RecordInUseException;
import com.amalitech.akoma.model.Booking;
import com.amalitech.akoma.model.Member;
import com.amalitech.akoma.model.NewBooking;
import com.amalitech.akoma.model.NewMember;
import java.time.Instant;
import java.time.OffsetDateTime;

/**
 * Exercises both DAOs against a database loaded with sql/01_schema.sql and
 * sql/02_seed.sql. Emails carry the run time and the demo booking is cancelled at
 * the end, so the demo can be run any number of times.
 */
public class AkomaDemo {

    // Seed rows used by the demo, found by natural key (class times are Accra, UTC+0).
    private static final String FRONT_DESK_STAFF = "Esi";
    private static final String EMPTY_SESSION_CLASS = "Spin";       // nobody booked (A24)
    private static final OffsetDateTime EMPTY_SESSION_START =
            OffsetDateTime.parse("2025-02-28T12:00Z");
    private static final String FULL_SESSION_CLASS = "Strength";    // 8 of 8 places (A4)
    private static final OffsetDateTime FULL_SESSION_START =
            OffsetDateTime.parse("2025-02-07T12:00Z");

    private final MemberDao memberDao;
    private final BookingDao bookingDao;
    private final Fixture fixture;
    private final long runId = Instant.now().getEpochSecond();

    private AkomaDemo(MemberDao memberDao, BookingDao bookingDao, Fixture fixture) {
        this.memberDao = memberDao;
        this.bookingDao = bookingDao;
        this.fixture = fixture;
    }

    public static void main(String[] args) {
        ConnectionProvider provider =
                new DriverManagerConnectionProvider(DatabaseConfig.fromEnvironment());
        SeedLookup seed = new SeedLookup(provider);
        Fixture fixture = new Fixture(
                seed.staffId(FRONT_DESK_STAFF),
                seed.sessionId(EMPTY_SESSION_CLASS, EMPTY_SESSION_START),
                seed.sessionId(FULL_SESSION_CLASS, FULL_SESSION_START));
        new AkomaDemo(new JdbcMemberDao(provider), new JdbcBookingDao(provider), fixture).run();
    }

    private void run() {
        Member member = registerAndUpdateMember();
        Booking booking = bookEmptySession(member);
        cancelAndRebook(booking);
        tryToOverbook(member);
        tryToDeleteMemberWithHistory(member);
        deleteMemberWithoutHistory();
        freePlace(booking);
    }

    private Member registerAndUpdateMember() {
        Member created = memberDao.create(
                new NewMember("Demo Member", "demo." + runId + "@example.com", null));
        print("Created", created);
        Member withPhone = new Member(
                created.memberId(), created.fullName(), created.email(), "0240000000");
        memberDao.update(withPhone);
        print("Updated", memberDao.findById(created.memberId()).orElseThrow());
        print("Members on file", memberDao.findAll().size());
        return withPhone;
    }

    private Booking bookEmptySession(Member member) {
        Booking booking = bookingDao.create(
                new NewBooking(member.memberId(), fixture.emptySessionId()),
                fixture.frontDeskStaffId());
        print("Booked", booking);
        return booking;
    }

    private void cancelAndRebook(Booking booking) {
        bookingDao.cancel(booking.bookingId(), fixture.frontDeskStaffId());
        print("Cancelled", bookingDao.findById(booking.bookingId()).orElseThrow());
        bookingDao.rebook(booking.bookingId(), fixture.frontDeskStaffId());
        print("Rebooked", bookingDao.findById(booking.bookingId()).orElseThrow());
        print("Member's bookings", bookingDao.findByMember(booking.memberId()));
    }

    private void tryToOverbook(Member member) {
        try {
            bookingDao.create(
                    new NewBooking(member.memberId(), fixture.fullSessionId()),
                    fixture.frontDeskStaffId());
            print("Unexpected", "a full class accepted a booking");
        } catch (ClassFullException e) {
            print("Refused", e.getMessage());
        }
    }

    private void tryToDeleteMemberWithHistory(Member member) {
        try {
            memberDao.delete(member.memberId());
            print("Unexpected", "a member with bookings was deleted");
        } catch (RecordInUseException e) {
            print("Refused", e.getMessage());
        }
    }

    private void deleteMemberWithoutHistory() {
        Member temporary = memberDao.create(
                new NewMember("Typo Entry", "typo." + runId + "@example.com", null));
        if (memberDao.delete(temporary.memberId())) {
            print("Deleted", temporary);
        } else {
            print("Unexpected", "a new member could not be found to delete");
        }
    }

    // Leaves the empty session with no BOOKED places, so Q1 still shows it at 0%.
    private void freePlace(Booking booking) {
        bookingDao.cancel(booking.bookingId(), fixture.frontDeskStaffId());
        print("Cancelled again", bookingDao.findById(booking.bookingId()).orElseThrow());
    }

    // Console output for a person running the demo; not production logging.
    private void print(String label, Object value) {
        System.out.println(label + ": " + value);
    }

    /** Ids of the seed rows the demo works with, looked up at start-up. */
    private record Fixture(long frontDeskStaffId, long emptySessionId, long fullSessionId) {
    }
}
