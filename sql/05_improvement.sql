-- Akoma Fitness Studio: improvement beyond the brief
-- Run after 01_schema.sql and 02_seed.sql. Axx = ambiguity log entry in MODEL.md.
--
-- member_booking_history_v: the full timeline of every booking, one row per audit
-- event, with everything staff need to settle a disputed charge or booking.
--
-- Why: the brief's first complaint is that when a member disputes a charge or a
-- booking, staff cannot reconstruct what happened. Q4 answers this for one member and
-- shows only the plan. A dispute is about money and about who changed the booking, so
-- this view adds the plan's price on the booking date and every audit event (created,
-- cancelled, rebooked), each with the staff member and time. A cancel followed by a
-- rebook therefore shows as both steps, not just the last one. Front desk can settle
-- any member's dispute with one parameterised SELECT instead of rewriting a six-table
-- join each time, and the price and audit history the owner asked for is finally read
-- back, not just stored.
--
-- The price is the plan's list price in effect on the booking date, not an invoice
-- line: a MONTHLY price is per month and a CLASS_PACK price per pack, so billing_unit
-- is shown next to it.

-- Class times are Accra local time, so date comparisons are too (as in 04).
SET TIME ZONE 'Africa/Accra';

-- The view reads a booking's audit events by booking_id. Without this index each
-- lookup scans the whole audit table, which grows with every create, cancel and
-- rebook. It lives here, with the view it serves; 01_schema.sql drops it with its table.
CREATE INDEX IF NOT EXISTS booking_audit_booking_idx ON booking_audit (booking_id);

DROP VIEW IF EXISTS member_booking_history_v;

CREATE VIEW member_booking_history_v AS
SELECT m.member_id,
       m.full_name     AS member_name,
       m.email,
       b.booking_id,
       ct.name         AS class_name,
       t.full_name     AS trainer_name,
       cs.starts_at,
       cs.delivery_mode,
       b.booked_at,
       b.status        AS current_status,
       p.name          AS plan_at_booking,
       pph.price_ghs   AS plan_price_ghs,
       p.billing_unit,
       ba.action,
       s.full_name     AS changed_by,
       ba.changed_at
FROM booking b
JOIN member m         ON m.member_id = b.member_id
JOIN class_session cs ON cs.class_session_id = b.class_session_id
JOIN class_type ct    ON ct.class_type_id = cs.class_type_id
JOIN trainer t        ON t.trainer_id = cs.trainer_id
-- Every create, cancel and rebook of the booking, with who made it (A15, A25, A28).
JOIN booking_audit ba ON ba.booking_id = b.booking_id
JOIN staff s          ON s.staff_id = ba.changed_by
-- The plan held at booked_at; valid_to is exclusive (A8, A10, A23).
LEFT JOIN membership ms
       ON ms.member_id = b.member_id
      AND ms.valid_from <= b.booked_at
      AND (ms.valid_to IS NULL OR b.booked_at < ms.valid_to)
LEFT JOIN plan p ON p.plan_id = ms.plan_id
-- The price in effect then: the latest effective_from on or before booked_at (A11).
LEFT JOIN plan_price_history pph
       ON pph.plan_id = p.plan_id
      AND pph.effective_from = (
          SELECT max(h.effective_from)
          FROM plan_price_history h
          WHERE h.plan_id = p.plan_id
            AND h.effective_from <= b.booked_at
      );

-- Sample dispute lookup: Kwame Owusu's full history. Matching on lower(email) uses
-- the case-insensitive unique index (A20), so any spelling of his email finds him.
SELECT booking_id, class_name, trainer_name, starts_at, current_status,
       plan_at_booking, plan_price_ghs, billing_unit,
       action, changed_by, changed_at
FROM member_booking_history_v
WHERE lower(email) = lower('Kwame.O@example.com')
ORDER BY starts_at, changed_at, booking_id;
