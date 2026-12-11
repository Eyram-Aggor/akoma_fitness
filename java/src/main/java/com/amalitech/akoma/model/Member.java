package com.amalitech.akoma.model;

/**
 * A stored member row.
 *
 * @param memberId surrogate key
 * @param fullName member's full name
 * @param email    unique email, compared ignoring case
 * @param phone    optional phone number, may be null
 */
public record Member(long memberId, String fullName, String email, String phone) {
}
