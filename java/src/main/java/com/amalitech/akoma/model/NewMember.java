package com.amalitech.akoma.model;

/**
 * The details needed to register a member; the database assigns the id.
 *
 * @param fullName member's full name
 * @param email    unique email, compared ignoring case
 * @param phone    optional phone number, may be null
 */
public record NewMember(String fullName, String email, String phone) {
}
