package com.amalitech.akoma.exception;

/**
 * Thrown when a row cannot be deleted because history still refers to it
 * (every foreign key is ON DELETE RESTRICT).
 */
public class RecordInUseException extends DataAccessException {

    public RecordInUseException(String message, Throwable cause) {
        super(message, cause);
    }
}
