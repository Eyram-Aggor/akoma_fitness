package com.amalitech.akoma.model;

import java.time.OffsetDateTime;

/**
 * A stored booking row.
 *
 * @param bookingId      surrogate key
 * @param memberId       the member holding the place
 * @param classSessionId the class session booked
 * @param bookedAt       when the place was (re)booked
 * @param status         booked or cancelled
 */
public record Booking(
        long bookingId,
        long memberId,
        long classSessionId,
        OffsetDateTime bookedAt,
        BookingStatus status) {
}
