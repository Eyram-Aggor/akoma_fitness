package com.amalitech.akoma.dao.jdbc;

import com.amalitech.akoma.dao.MemberDao;
import com.amalitech.akoma.db.ConnectionProvider;
import com.amalitech.akoma.exception.DataAccessException;
import com.amalitech.akoma.exception.RecordInUseException;
import com.amalitech.akoma.model.Member;
import com.amalitech.akoma.model.NewMember;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

/** {@link MemberDao} over JDBC. Every statement is a {@link PreparedStatement}. */
public class JdbcMemberDao implements MemberDao {

    private static final String COLUMNS = "member_id, full_name, email, phone";
    private static final String INSERT_SQL =
            "INSERT INTO member (full_name, email, phone) VALUES (?, ?, ?) RETURNING " + COLUMNS;
    private static final String FIND_BY_ID_SQL =
            "SELECT " + COLUMNS + " FROM member WHERE member_id = ?";
    private static final String FIND_ALL_SQL =
            "SELECT " + COLUMNS + " FROM member ORDER BY member_id";
    private static final String UPDATE_SQL =
            "UPDATE member SET full_name = ?, email = ?, phone = ? WHERE member_id = ?";
    private static final String DELETE_SQL = "DELETE FROM member WHERE member_id = ?";
    private static final String FOREIGN_KEY_VIOLATION = "23503";

    private final ConnectionProvider connectionProvider;

    public JdbcMemberDao(ConnectionProvider connectionProvider) {
        this.connectionProvider = connectionProvider;
    }

    @Override
    public Member create(NewMember member) {
        try (Connection connection = connectionProvider.getConnection();
                PreparedStatement statement = connection.prepareStatement(INSERT_SQL)) {
            statement.setString(1, member.fullName());
            statement.setString(2, member.email());
            statement.setString(3, member.phone());
            try (ResultSet row = statement.executeQuery()) {
                if (!row.next()) {
                    throw new SQLException("INSERT ... RETURNING returned no member row");
                }
                return toMember(row);
            }
        } catch (SQLException e) {
            throw new DataAccessException("Could not create member " + member.email(), e);
        }
    }

    @Override
    public Optional<Member> findById(long memberId) {
        try (Connection connection = connectionProvider.getConnection();
                PreparedStatement statement = connection.prepareStatement(FIND_BY_ID_SQL)) {
            statement.setLong(1, memberId);
            try (ResultSet row = statement.executeQuery()) {
                return row.next() ? Optional.of(toMember(row)) : Optional.empty();
            }
        } catch (SQLException e) {
            throw new DataAccessException("Could not read member " + memberId, e);
        }
    }

    @Override
    public List<Member> findAll() {
        try (Connection connection = connectionProvider.getConnection();
                PreparedStatement statement = connection.prepareStatement(FIND_ALL_SQL);
                ResultSet rows = statement.executeQuery()) {
            List<Member> members = new ArrayList<>();
            while (rows.next()) {
                members.add(toMember(rows));
            }
            return members;
        } catch (SQLException e) {
            throw new DataAccessException("Could not read members", e);
        }
    }

    @Override
    public boolean update(Member member) {
        try (Connection connection = connectionProvider.getConnection();
                PreparedStatement statement = connection.prepareStatement(UPDATE_SQL)) {
            statement.setString(1, member.fullName());
            statement.setString(2, member.email());
            statement.setString(3, member.phone());
            statement.setLong(4, member.memberId());
            return statement.executeUpdate() == 1;
        } catch (SQLException e) {
            throw new DataAccessException("Could not update member " + member.memberId(), e);
        }
    }

    @Override
    public boolean delete(long memberId) {
        try (Connection connection = connectionProvider.getConnection();
                PreparedStatement statement = connection.prepareStatement(DELETE_SQL)) {
            statement.setLong(1, memberId);
            return statement.executeUpdate() == 1;
        } catch (SQLException e) {
            throw deleteFailure(memberId, e);
        }
    }

    private DataAccessException deleteFailure(long memberId, SQLException cause) {
        if (FOREIGN_KEY_VIOLATION.equals(cause.getSQLState())) {
            return new RecordInUseException(
                    "Member " + memberId + " has history and cannot be deleted", cause);
        }
        return new DataAccessException("Could not delete member " + memberId, cause);
    }

    private Member toMember(ResultSet row) throws SQLException {
        return new Member(
                row.getLong("member_id"),
                row.getString("full_name"),
                row.getString("email"),
                row.getString("phone"));
    }
}
