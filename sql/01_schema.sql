-- Akoma Fitness Studio: physical schema (PostgreSQL 17)
-- Maps the logical ERD in MODEL.md section 2 one to one. Axx = ambiguity log entry.
--
-- Referential actions: every foreign key uses ON DELETE RESTRICT. Business rows are
-- never deleted (MODEL.md section 3), so a parent that still has history must not
-- disappear and no child row may be removed by a cascade. Surrogate keys never
-- change, so ON UPDATE keeps the default.

DROP TABLE IF EXISTS member_note, booking_audit, booking, class_session, trainer,
    class_type, membership, plan_price_history, plan, member, staff CASCADE;
DROP FUNCTION IF EXISTS enforce_booking_capacity(), enforce_capacity_not_below_booked();

-- Needed for the membership exclusion constraint: lets a GiST index compare
-- member_id with "=" alongside the date range overlap "&&".
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- Staff record every change (A13, A25, A26).
CREATE TABLE staff (
    staff_id  bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name varchar(100) NOT NULL,
    role      varchar(30)  NOT NULL
);

CREATE TABLE member (
    member_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name varchar(100) NOT NULL,
    email     varchar(254) NOT NULL,
    phone     varchar(20)
);

-- Email is a candidate key, compared ignoring case (A5, A20).
CREATE UNIQUE INDEX member_email_uk ON member (lower(email));

CREATE TABLE plan (
    plan_id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name             varchar(30) NOT NULL UNIQUE,
    billing_unit     varchar(10) NOT NULL
        CHECK (billing_unit IN ('MONTH', 'PACK', 'CLASS')),
    classes_included int,
    -- Only a pack carries a class count (A18).
    CONSTRAINT plan_classes_included_ck CHECK (
        (billing_unit = 'PACK' AND classes_included > 0)
        OR (billing_unit <> 'PACK' AND classes_included IS NULL)
    )
);

-- One row per price; the current price is the latest effective_from (A11, A27).
CREATE TABLE plan_price_history (
    plan_price_id  bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    plan_id        bigint        NOT NULL REFERENCES plan ON DELETE RESTRICT,
    price_ghs      numeric(8, 2) NOT NULL CHECK (price_ghs >= 0),
    effective_from date          NOT NULL,
    changed_by     bigint        NOT NULL REFERENCES staff ON DELETE RESTRICT,
    changed_at     timestamptz   NOT NULL DEFAULT now(),
    CONSTRAINT plan_price_history_plan_effective_uk UNIQUE (plan_id, effective_from)
);

-- One row per plan period; valid_to is exclusive, null = current plan (A8, A10, A23).
CREATE TABLE membership (
    membership_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    member_id     bigint      NOT NULL REFERENCES member ON DELETE RESTRICT,
    plan_id       bigint      NOT NULL REFERENCES plan ON DELETE RESTRICT,
    valid_from    date        NOT NULL,
    valid_to      date,
    changed_by    bigint      NOT NULL REFERENCES staff ON DELETE RESTRICT,
    changed_at    timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT membership_period_ck CHECK (valid_to IS NULL OR valid_to > valid_from),
    -- A member's periods never overlap, so one plan applies on any date (A23).
    CONSTRAINT membership_no_overlap_ex EXCLUDE USING gist (
        member_id WITH =,
        daterange(valid_from, valid_to, '[)') WITH &&
    )
);

CREATE TABLE class_type (
    class_type_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name          varchar(50) NOT NULL UNIQUE
);

CREATE TABLE trainer (
    trainer_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name  varchar(100) NOT NULL
);

-- One scheduled occurrence of a class (A1, A2, A6, A7).
CREATE TABLE class_session (
    class_session_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    class_type_id    bigint      NOT NULL REFERENCES class_type ON DELETE RESTRICT,
    trainer_id       bigint      NOT NULL REFERENCES trainer ON DELETE RESTRICT,
    starts_at        timestamptz NOT NULL,
    capacity         int         NOT NULL CHECK (capacity > 0),
    delivery_mode    varchar(10) NOT NULL DEFAULT 'IN_PERSON'
        CHECK (delivery_mode IN ('IN_PERSON', 'VIRTUAL'))
);

-- Bookings are cancelled, never deleted (A15); a rebook reactivates the row (A28).
CREATE TABLE booking (
    booking_id       bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    member_id        bigint      NOT NULL REFERENCES member ON DELETE RESTRICT,
    class_session_id bigint      NOT NULL REFERENCES class_session ON DELETE RESTRICT,
    booked_at        timestamptz NOT NULL DEFAULT now(),
    status           varchar(10) NOT NULL DEFAULT 'BOOKED'
        CHECK (status IN ('BOOKED', 'CANCELLED')),
    -- One booking per member per session (A22).
    CONSTRAINT booking_member_session_uk UNIQUE (member_id, class_session_id)
);

-- The capacity trigger counts bookings per session; without this index every
-- booking would scan the whole table. The unique key above leads with member_id,
-- so it cannot serve this lookup.
CREATE INDEX booking_class_session_idx ON booking (class_session_id);

CREATE TABLE booking_audit (
    booking_audit_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id       bigint      NOT NULL REFERENCES booking ON DELETE RESTRICT,
    action           varchar(10) NOT NULL
        CHECK (action IN ('CREATED', 'CANCELLED', 'REBOOKED')),
    changed_by       bigint      NOT NULL REFERENCES staff ON DELETE RESTRICT,
    changed_at       timestamptz NOT NULL DEFAULT now()
);

-- A booking's history is read by booking_id (e.g. the dispute view in
-- 05_improvement.sql). Without this index each lookup scans an audit table that
-- grows with every create, cancel and rebook.
CREATE INDEX booking_audit_booking_idx ON booking_audit (booking_id);

-- Dated notes, one row each, kept apart from member (A16, A17).
CREATE TABLE member_note (
    member_note_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    member_id      bigint      NOT NULL REFERENCES member ON DELETE RESTRICT,
    note_text      text        NOT NULL,
    created_by     bigint      NOT NULL REFERENCES staff ON DELETE RESTRICT,
    created_at     timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------------
-- Capacity rule (A3, A21): BOOKED rows per session can never exceed capacity.
--
-- A CHECK constraint cannot count rows in another table, so a trigger does it.
-- The trigger first locks the session row (SELECT ... FOR UPDATE). Two people
-- booking the last place at the same time are therefore served one after the
-- other: the second waits, then counts the first booking and is refused.
-- This relies on PostgreSQL's default READ COMMITTED isolation, where each
-- statement in the function sees rows committed before it started.
-- ---------------------------------------------------------------------------
CREATE FUNCTION enforce_booking_capacity() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    session_capacity int;
    booked_count     int;
BEGIN
    -- Only a row that takes a place needs checking: a new BOOKED row, a rebook,
    -- or a booking moved to another session.
    IF NEW.status <> 'BOOKED'
       OR (TG_OP = 'UPDATE' AND OLD.status = 'BOOKED'
           AND OLD.class_session_id = NEW.class_session_id) THEN
        RETURN NEW;
    END IF;

    SELECT capacity INTO session_capacity
    FROM class_session
    WHERE class_session_id = NEW.class_session_id
    FOR UPDATE;

    SELECT count(*) INTO booked_count
    FROM booking
    WHERE class_session_id = NEW.class_session_id
      AND status = 'BOOKED';

    IF booked_count >= session_capacity THEN
        -- Own SQLSTATE (AK001 = class full), so the application can tell a full
        -- class apart from any other check violation, such as a capacity cut below.
        RAISE EXCEPTION 'Class session % is full (capacity %)',
            NEW.class_session_id, session_capacity
            USING ERRCODE = 'AK001';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER booking_capacity_trg
    BEFORE INSERT OR UPDATE OF status, class_session_id ON booking
    FOR EACH ROW EXECUTE FUNCTION enforce_booking_capacity();

-- The same rule from the other side: capacity cannot be cut below the places
-- already booked. Updating the session row takes the same lock as above.
CREATE FUNCTION enforce_capacity_not_below_booked() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    booked_count int;
BEGIN
    SELECT count(*) INTO booked_count
    FROM booking
    WHERE class_session_id = NEW.class_session_id
      AND status = 'BOOKED';

    IF booked_count > NEW.capacity THEN
        RAISE EXCEPTION 'Class session % already has % bookings; capacity % is too low',
            NEW.class_session_id, booked_count, NEW.capacity
            USING ERRCODE = 'check_violation';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER class_session_capacity_trg
    BEFORE UPDATE OF capacity ON class_session
    FOR EACH ROW EXECUTE FUNCTION enforce_capacity_not_below_booked();
