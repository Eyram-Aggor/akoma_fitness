-- Akoma Fitness Studio: the capacity rule in action (A4, A21).
-- Run after 02_seed.sql, e.g. psql -f sql/03_capacity_demo.sql.
-- Each failing statement is rolled back on its own, so no data changes.

SET TIME ZONE 'Africa/Accra';

\echo 'Strength 2025-02-07 12:00: places booked against capacity'
SELECT cs.class_session_id, cs.capacity, count(b.booking_id) AS booked
FROM class_session cs
JOIN class_type ct ON ct.class_type_id = cs.class_type_id
LEFT JOIN booking b ON b.class_session_id = cs.class_session_id AND b.status = 'BOOKED'
WHERE ct.name = 'Strength' AND cs.starts_at = '2025-02-07 12:00'
GROUP BY cs.class_session_id, cs.capacity;

\echo 'Export booking 94 (Esi Quaye) would be the 9th of 8 places: expect ERROR'
INSERT INTO booking (member_id, class_session_id, booked_at)
SELECT m.member_id, cs.class_session_id, cs.starts_at
FROM member m
CROSS JOIN class_session cs
JOIN class_type ct ON ct.class_type_id = cs.class_type_id
WHERE m.email = 'esi.q@example.com'
  AND ct.name = 'Strength' AND cs.starts_at = '2025-02-07 12:00';

\echo 'Cutting the capacity below the places already booked: expect ERROR'
UPDATE class_session cs
SET capacity = 7
FROM class_type ct
WHERE ct.class_type_id = cs.class_type_id
  AND ct.name = 'Strength' AND cs.starts_at = '2025-02-07 12:00';
