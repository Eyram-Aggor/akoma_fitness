package com.amalitech.akoma.exception;

/** Thrown when the database refuses a booking because the class session is full. */
public class ClassFullException extends DataAccessException {

    public ClassFullException(String message, Throwable cause) {
        super(message, cause);
    }
}
