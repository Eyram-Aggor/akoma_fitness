-- Akoma Fitness Studio: the capacity rule in action (A4, A21).
-- Run after 02_seed.sql, e.g. psql -d akoma -f sql/03_capacity_demo.sql.
-- Each check expects the database to refuse the change: it prints a NOTICE when
-- it is refused and fails with an ERROR if it is accepted. No data changes.

SET TIME ZONE 'Africa/Accra';

\echo 'Strength 2025-02-07 12:00: places booked against capacity'
SELECT cs.class_session_id, cs.capacity, count(b.booking_id) AS booked
FROM class_session cs
JOIN class_type ct ON ct.class_type_id = cs.class_type_id
LEFT JOIN booking b ON b.class_session_id = cs.class_session_id AND b.status = 'BOOKED'
WHERE ct.name = 'Strength' AND cs.starts_at = '2025-02-07 12:00'
GROUP BY cs.class_session_id, cs.capacity;

\echo 'Export booking 94 (Esi Quaye) would be the 9th of 8 places: expect it refused'
DO $$
BEGIN
    INSERT INTO booking (member_id, class_session_id, booked_at)
    SELECT m.member_id, cs.class_session_id, cs.starts_at
    FROM member m
    CROSS JOIN class_session cs
    JOIN class_type ct ON ct.class_type_id = cs.class_type_id
    WHERE m.email = 'esi.q@example.com'
      AND ct.name = 'Strength' AND cs.starts_at = '2025-02-07 12:00';
    RAISE EXCEPTION 'Capacity rule broken: a 9th booking was accepted for 8 places';
EXCEPTION
    WHEN SQLSTATE 'AK001' THEN
        RAISE NOTICE 'Refused as expected: %', SQLERRM;
END;
$$;

\echo 'Cutting the capacity below the places already booked: expect it refused'
DO $$
BEGIN
    UPDATE class_session cs
    SET capacity = 7
    FROM class_type ct
    WHERE ct.class_type_id = cs.class_type_id
      AND ct.name = 'Strength' AND cs.starts_at = '2025-02-07 12:00';
    RAISE EXCEPTION 'Capacity rule broken: capacity was cut below the places booked';
EXCEPTION
    WHEN check_violation THEN
        RAISE NOTICE 'Refused as expected: %', SQLERRM;
END;
$$;
