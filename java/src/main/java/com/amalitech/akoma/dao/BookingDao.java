package com.amalitech.akoma.dao;

import com.amalitech.akoma.model.Booking;
import com.amalitech.akoma.model.NewBooking;
import java.util.List;
import java.util.Optional;

/**
 * Create, read, update and delete for bookings. Bookings are history, so they are
 * never removed: "delete" is {@link #cancel}, and "update" is a status change
 * ({@link #cancel} or {@link #rebook}). Every write records a booking_audit row
 * naming the staff member who made it, in the same transaction.
 */
public interface BookingDao {

    /**
     * @throws com.amalitech.akoma.exception.ClassFullException if the session is full
     */
    Booking create(NewBooking booking, long staffId);

    Optional<Booking> findById(long bookingId);

    List<Booking> findByMember(long memberId);

    /** Returns false when there is no BOOKED booking with the given id. */
    boolean cancel(long bookingId, long staffId);

    /**
     * Reactivates a cancelled booking. Returns false when there is no CANCELLED
     * booking with the given id.
     *
     * @throws com.amalitech.akoma.exception.ClassFullException if the session is full
     */
    boolean rebook(long bookingId, long staffId);
}
