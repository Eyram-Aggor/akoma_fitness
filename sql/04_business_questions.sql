-- Akoma Fitness Studio: answers to the questions in BUSINESS_QUESTIONS.md
-- Run after 01_schema.sql and 02_seed.sql. "Today" is 2025-02-28 and "last month"
-- is February 2025. Axx = ambiguity log entry in MODEL.md.
-- Only BOOKED rows count as bookings; cancelled ones free their place (A3, A12).

-- Class times are Accra local time, so the date boundaries below are too.
SET TIME ZONE 'Africa/Accra';

-- Q1. Fill rate of every February session, including sessions nobody booked (A24).
-- The status filter sits in the LEFT JOIN so an unbooked session keeps a count of 0.
-- capacity is CHECK (capacity > 0) in the schema, so the division is always safe.
SELECT cs.class_session_id,
       ct.name                                                AS class_name,
       cs.starts_at,
       cs.capacity,
       count(b.booking_id)                                    AS booked,
       round(100.0 * count(b.booking_id) / cs.capacity, 1)    AS fill_pct
FROM class_session cs
JOIN class_type ct ON ct.class_type_id = cs.class_type_id
LEFT JOIN booking b
       ON b.class_session_id = cs.class_session_id
      AND b.status = 'BOOKED'
WHERE cs.starts_at >= DATE '2025-02-01'
  AND cs.starts_at <  DATE '2025-03-01'
GROUP BY cs.class_session_id, ct.name, cs.starts_at, cs.capacity
ORDER BY cs.starts_at;

-- Q2. Trainers ranked by February bookings on the sessions they led (A6);
-- trainers with no February bookings are kept with 0.
SELECT t.trainer_id,
       t.full_name,
       count(b.booking_id) AS february_bookings
FROM trainer t
LEFT JOIN class_session cs
       ON cs.trainer_id = t.trainer_id
      AND cs.starts_at >= DATE '2025-02-01'
      AND cs.starts_at <  DATE '2025-03-01'
LEFT JOIN booking b
       ON b.class_session_id = cs.class_session_id
      AND b.status = 'BOOKED'
GROUP BY t.trainer_id, t.full_name
ORDER BY february_bookings DESC, t.full_name;

-- Q3. Members with no BOOKED class in the 30 days up to 2025-02-28, including
-- members who never booked (A12, A24). NOT EXISTS keeps every such member.
-- The window is 30 calendar days, 2025-01-30 to 2025-02-28 inclusive.
SELECT m.member_id,
       m.full_name,
       m.email
FROM member m
WHERE NOT EXISTS (
    SELECT 1
    FROM booking b
    JOIN class_session cs ON cs.class_session_id = b.class_session_id
    WHERE b.member_id = m.member_id
      AND b.status = 'BOOKED'
      AND cs.starts_at >= DATE '2025-01-30'
      AND cs.starts_at <  DATE '2025-03-01'
)
ORDER BY m.full_name;

-- Q4. Every booking Kwame Owusu made, cancelled ones included, with the class, its
-- time and the plan he held at booked_at (A9, A10). Found by email, his unique key.
SELECT b.booking_id,
       ct.name      AS class_name,
       cs.starts_at,
       b.booked_at,
       b.status,
       p.name       AS plan_at_booking
FROM member m
JOIN booking b        ON b.member_id = m.member_id
JOIN class_session cs ON cs.class_session_id = b.class_session_id
JOIN class_type ct    ON ct.class_type_id = cs.class_type_id
LEFT JOIN membership ms
       ON ms.member_id = m.member_id
      AND ms.valid_from <= b.booked_at
      AND (ms.valid_to IS NULL OR b.booked_at < ms.valid_to)
LEFT JOIN plan p ON p.plan_id = ms.plan_id
WHERE m.email = 'kwame.o@example.com'
ORDER BY b.booked_at;

-- Q5. The plan Yaa Boateng held on 2025-02-01; valid_to is exclusive (A8, A23).
SELECT m.full_name,
       p.name AS plan_name,
       ms.valid_from,
       ms.valid_to
FROM member m
JOIN membership ms ON ms.member_id = m.member_id
JOIN plan p        ON p.plan_id = ms.plan_id
WHERE m.email = 'yaa.b@example.com'
  AND ms.valid_from <= DATE '2025-02-01'
  AND (ms.valid_to IS NULL OR ms.valid_to > DATE '2025-02-01');
