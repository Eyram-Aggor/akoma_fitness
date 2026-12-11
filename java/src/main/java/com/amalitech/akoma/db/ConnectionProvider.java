package com.amalitech.akoma.db;

import java.sql.Connection;
import java.sql.SQLException;

/** Supplies open JDBC connections; the caller closes each one. */
public interface ConnectionProvider {

    Connection getConnection() throws SQLException;
}
