package com.amalitech.akoma.exception;

/** Thrown when a database operation fails; always carries the SQL cause. */
public class DataAccessException extends RuntimeException {

    public DataAccessException(String message, Throwable cause) {
        super(message, cause);
    }
}
