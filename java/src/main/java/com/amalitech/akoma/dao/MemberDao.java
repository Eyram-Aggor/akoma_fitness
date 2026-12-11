package com.amalitech.akoma.dao;

import com.amalitech.akoma.model.Member;
import com.amalitech.akoma.model.NewMember;
import java.util.List;
import java.util.Optional;

/** Create, read, update and delete for members. */
public interface MemberDao {

    Member create(NewMember member);

    Optional<Member> findById(long memberId);

    List<Member> findAll();

    /** Returns false when no member has the given id. */
    boolean update(Member member);

    /**
     * Returns false when no member has the given id.
     *
     * @throws com.amalitech.akoma.exception.RecordInUseException if the member has
     *         bookings, memberships or notes, which are history and are never deleted
     */
    boolean delete(long memberId);
}
