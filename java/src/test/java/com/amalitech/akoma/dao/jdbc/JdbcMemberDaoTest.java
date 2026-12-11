package com.amalitech.akoma.dao.jdbc;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.amalitech.akoma.exception.RecordInUseException;
import com.amalitech.akoma.model.Member;
import com.amalitech.akoma.model.NewBooking;
import com.amalitech.akoma.model.NewMember;
import java.sql.SQLException;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/** Runs against the database from sql/01_schema.sql; every test is rolled back. */
class JdbcMemberDaoTest {

    private static final long UNKNOWN_ID = -1;

    private RollbackConnectionProvider provider;
    private JdbcMemberDao memberDao;

    @BeforeEach
    void openTransaction() throws SQLException {
        provider = new RollbackConnectionProvider();
        memberDao = new JdbcMemberDao(provider);
    }

    @AfterEach
    void rollBack() throws SQLException {
        provider.close();
    }

    @Test
    void createdMemberCanBeReadBack() {
        Member created = memberDao.create(newMember());

        assertEquals(Optional.of(created), memberDao.findById(created.memberId()));
    }

    @Test
    void findByIdIsEmptyForUnknownMember() {
        assertTrue(memberDao.findById(UNKNOWN_ID).isEmpty());
    }

    @Test
    void findAllIncludesCreatedMember() {
        Member created = memberDao.create(newMember());

        assertTrue(memberDao.findAll().contains(created));
    }

    @Test
    void updateStoresNewDetails() {
        Member created = memberDao.create(newMember());
        Member changed = new Member(
                created.memberId(), "New Name", created.email(), "0240000000");

        memberDao.update(changed);

        assertEquals(Optional.of(changed), memberDao.findById(created.memberId()));
    }

    @Test
    void updateReturnsFalseForUnknownMember() {
        Member unknown = new Member(UNKNOWN_ID, "Nobody", "nobody@example.com", null);

        assertFalse(memberDao.update(unknown));
    }

    @Test
    void deleteRemovesMemberWithoutHistory() {
        Member created = memberDao.create(newMember());

        memberDao.delete(created.memberId());

        assertTrue(memberDao.findById(created.memberId()).isEmpty());
    }

    @Test
    void deleteRefusesMemberWithBookings() throws SQLException {
        TestData data = new TestData(provider.getConnection());
        Member created = memberDao.create(newMember());
        new JdbcBookingDao(provider).create(
                new NewBooking(created.memberId(), data.classSession(1)), data.staff());

        assertThrows(RecordInUseException.class, () -> memberDao.delete(created.memberId()));
    }

    private static NewMember newMember() {
        return new NewMember("Test Member", UUID.randomUUID() + "@example.com", null);
    }
}
