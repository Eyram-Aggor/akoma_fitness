package com.amalitech.akoma.model;

/**
 * A request for a member to take a place in a class session.
 *
 * @param memberId       the member booking
 * @param classSessionId the class session to book
 */
public record NewBooking(long memberId, long classSessionId) {
}
