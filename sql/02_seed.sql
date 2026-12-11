-- Akoma Fitness Studio: seed data from data/*.csv
-- Run after 01_schema.sql. Axx = ambiguity log entry in MODEL.md.
-- Rows are linked by natural values (email, names, start time) rather than
-- hard-coded ids, so the script does not depend on generated key values.

-- Class times in the export are Accra local time (UTC+0).
SET TIME ZONE 'Africa/Accra';

BEGIN;

-- "Legacy import" authors every row migrated from the CSVs; Esi and Owner made
-- the logged plan changes (A26).
INSERT INTO staff (full_name, role) VALUES
    ('Legacy import', 'LEGACY_IMPORT'),
    ('Esi',           'FRONT_DESK'),
    ('Owner',         'OWNER');

-- Members, once each, emails lower-cased (A5, A20). Adwoa Boakye is not in the
-- export: she has never booked, so Q3 can be tested (A24).
INSERT INTO member (full_name, email, phone) VALUES
    ('Ama Darko',     'ama.d@example.com',    '0244332211'),
    ('Kwame Owusu',   'kwame.o@example.com',  '0201234567'),
    ('Akosua Mensah', 'akosua.m@example.com', '0244000111'),
    ('Esi Quaye',     'esi.q@example.com',    '0244880007'),
    ('Yaw Antwi',     'yaw.a@example.com',    '0208765432'),
    ('Efua Sarpong',  'efua.s@example.com',   '0246677889'),
    ('Nana Asante',   'nana.a@example.com',   '0277001122'),
    ('Yaa Boateng',   'yaa.b@example.com',    '0209988776'),
    ('Kofi Adjei',    'kofi.a@example.com',   '0559911223'),
    ('Kojo Anane',    'kojo.a@example.com',   '0201110002'),
    ('Abena Osei',    'abena.o@example.com',  '0209990003'),
    ('Adwoa Boakye',  'adwoa.b@example.com',  '0245550004');

INSERT INTO plan (name, billing_unit, classes_included) VALUES
    ('MONTHLY',       'MONTH', NULL),
    ('CLASS_PACK',    'PACK',  10),
    ('PAY_AS_YOU_GO', 'CLASS', NULL);

-- Prices from plans.csv, in force from the assumed start date (A27).
INSERT INTO plan_price_history (plan_id, price_ghs, effective_from, changed_by, changed_at)
SELECT p.plan_id, v.price_ghs, DATE '2025-01-01', s.staff_id, TIMESTAMPTZ '2025-01-01 00:00'
FROM (VALUES
        ('MONTHLY',       200.00),
        ('CLASS_PACK',    180.00),
        ('PAY_AS_YOU_GO',  25.00)
     ) AS v (plan_name, price_ghs)
JOIN plan  p ON p.name = v.plan_name
JOIN staff s ON s.full_name = 'Legacy import';

-- Memberships. First periods start 2025-01-01 on the plan held before any logged
-- change, or the current plan if none (A8). The three plan_changes.csv rows close
-- the old period on changed_on and open the new one, recorded by Esi or Owner.
-- changed_at for legacy rows is the start date, as the real time is unknown.
INSERT INTO membership (member_id, plan_id, valid_from, valid_to, changed_by, changed_at)
SELECT m.member_id, p.plan_id, v.valid_from, v.valid_to, s.staff_id, v.valid_from
FROM (VALUES
        ('ama.d@example.com',    'MONTHLY',       DATE '2025-01-01', NULL::date,        'Legacy import'),
        ('kwame.o@example.com',  'PAY_AS_YOU_GO', DATE '2025-01-01', DATE '2025-02-10', 'Legacy import'),
        ('kwame.o@example.com',  'MONTHLY',       DATE '2025-02-10', NULL,              'Esi'),
        ('akosua.m@example.com', 'CLASS_PACK',    DATE '2025-01-01', DATE '2025-01-25', 'Legacy import'),
        ('akosua.m@example.com', 'MONTHLY',       DATE '2025-01-25', NULL,              'Esi'),
        ('esi.q@example.com',    'CLASS_PACK',    DATE '2025-01-01', NULL,              'Legacy import'),
        ('yaw.a@example.com',    'CLASS_PACK',    DATE '2025-01-01', NULL,              'Legacy import'),
        ('efua.s@example.com',   'MONTHLY',       DATE '2025-01-01', NULL,              'Legacy import'),
        ('nana.a@example.com',   'PAY_AS_YOU_GO', DATE '2025-01-01', NULL,              'Legacy import'),
        ('yaa.b@example.com',    'MONTHLY',       DATE '2025-01-01', DATE '2025-02-14', 'Legacy import'),
        ('yaa.b@example.com',    'CLASS_PACK',    DATE '2025-02-14', NULL,              'Owner'),
        ('kofi.a@example.com',   'CLASS_PACK',    DATE '2025-01-01', NULL,              'Legacy import'),
        ('kojo.a@example.com',   'PAY_AS_YOU_GO', DATE '2025-01-01', NULL,              'Legacy import'),
        ('abena.o@example.com',  'MONTHLY',       DATE '2025-01-01', NULL,              'Legacy import'),
        ('adwoa.b@example.com',  'MONTHLY',       DATE '2025-01-01', NULL,              'Legacy import')
     ) AS v (email, plan_name, valid_from, valid_to, staff_name)
JOIN member m ON m.email = v.email
JOIN plan   p ON p.name = v.plan_name
JOIN staff  s ON s.full_name = v.staff_name;

INSERT INTO class_type (name) VALUES
    ('HIIT'), ('Pilates'), ('Spin'), ('Strength'), ('Yoga');

INSERT INTO trainer (full_name) VALUES
    ('Comfort A.'), ('Daniel K.'), ('Priscilla O.');

-- The 20 sessions in the export, plus Spin on 2025-02-28 that nobody booked,
-- so Q1 can be tested (A24).
INSERT INTO class_session (class_type_id, trainer_id, starts_at, capacity)
SELECT ct.class_type_id, t.trainer_id, v.starts_at, v.capacity
FROM (VALUES
        ('Yoga',     'Comfort A.',   TIMESTAMPTZ '2025-01-20 07:00', 12),
        ('HIIT',     'Daniel K.',    TIMESTAMPTZ '2025-02-03 07:00', 10),
        ('Pilates',  'Comfort A.',   TIMESTAMPTZ '2025-02-04 12:00',  8),
        ('Yoga',     'Comfort A.',   TIMESTAMPTZ '2025-02-05 18:00', 12),
        ('Spin',     'Daniel K.',    TIMESTAMPTZ '2025-02-06 07:00', 10),
        ('Strength', 'Priscilla O.', TIMESTAMPTZ '2025-02-07 12:00',  8),
        ('Yoga',     'Comfort A.',   TIMESTAMPTZ '2025-02-10 12:00', 12),
        ('Spin',     'Daniel K.',    TIMESTAMPTZ '2025-02-11 18:00', 10),
        ('Strength', 'Priscilla O.', TIMESTAMPTZ '2025-02-12 07:00',  8),
        ('HIIT',     'Daniel K.',    TIMESTAMPTZ '2025-02-13 12:00', 10),
        ('Pilates',  'Comfort A.',   TIMESTAMPTZ '2025-02-14 18:00',  8),
        ('Strength', 'Priscilla O.', TIMESTAMPTZ '2025-02-17 18:00',  8),
        ('HIIT',     'Daniel K.',    TIMESTAMPTZ '2025-02-18 07:00', 10),
        ('Pilates',  'Comfort A.',   TIMESTAMPTZ '2025-02-19 12:00',  8),
        ('Yoga',     'Comfort A.',   TIMESTAMPTZ '2025-02-20 18:00', 12),
        ('Spin',     'Daniel K.',    TIMESTAMPTZ '2025-02-21 07:00', 10),
        ('Pilates',  'Comfort A.',   TIMESTAMPTZ '2025-02-24 07:00',  8),
        ('Yoga',     'Comfort A.',   TIMESTAMPTZ '2025-02-25 12:00', 12),
        ('Spin',     'Daniel K.',    TIMESTAMPTZ '2025-02-26 18:00', 10),
        ('Strength', 'Priscilla O.', TIMESTAMPTZ '2025-02-27 07:00',  8),
        ('Spin',     'Daniel K.',    TIMESTAMPTZ '2025-02-28 12:00', 10)
     ) AS v (class_name, trainer_name, starts_at, capacity)
JOIN class_type ct ON ct.name = v.class_name
JOIN trainer    t  ON t.full_name = v.trainer_name
ORDER BY v.starts_at;

-- Bookings from class_bookings.csv, inserted in csv_id order so the generated
-- booking_id equals the export's booking_id. booked_at = class start (A9).
--   * Booking 94 (Esi Quaye, Strength 2025-02-07 12:00) is left out: it is the
--     9th booking for 8 places (A4). sql/03_capacity_demo.sql shows it failing.
--   * Booking 95 is left out: a duplicate of booking 6 with an upper-case email (A5, A22).
INSERT INTO booking (member_id, class_session_id, booked_at)
SELECT m.member_id, cs.class_session_id, cs.starts_at
FROM (VALUES
    ( 1, 'ama.d@example.com', 'HIIT', '2025-02-03 07:00'),
    ( 2, 'kwame.o@example.com', 'HIIT', '2025-02-03 07:00'),
    ( 3, 'akosua.m@example.com', 'HIIT', '2025-02-03 07:00'),
    ( 4, 'esi.q@example.com', 'HIIT', '2025-02-03 07:00'),
    ( 5, 'yaw.a@example.com', 'HIIT', '2025-02-03 07:00'),
    ( 6, 'kwame.o@example.com', 'Pilates', '2025-02-04 12:00'),
    ( 7, 'ama.d@example.com', 'Pilates', '2025-02-04 12:00'),
    ( 8, 'akosua.m@example.com', 'Pilates', '2025-02-04 12:00'),
    ( 9, 'efua.s@example.com', 'Pilates', '2025-02-04 12:00'),
    (10, 'yaw.a@example.com', 'Pilates', '2025-02-04 12:00'),
    (11, 'esi.q@example.com', 'Yoga', '2025-02-05 18:00'),
    (12, 'kwame.o@example.com', 'Yoga', '2025-02-05 18:00'),
    (13, 'ama.d@example.com', 'Yoga', '2025-02-05 18:00'),
    (14, 'yaw.a@example.com', 'Yoga', '2025-02-05 18:00'),
    (15, 'nana.a@example.com', 'Yoga', '2025-02-05 18:00'),
    (16, 'akosua.m@example.com', 'Yoga', '2025-02-05 18:00'),
    (17, 'yaa.b@example.com', 'Yoga', '2025-02-05 18:00'),
    (18, 'kofi.a@example.com', 'Yoga', '2025-02-05 18:00'),
    (19, 'efua.s@example.com', 'Yoga', '2025-02-05 18:00'),
    (20, 'nana.a@example.com', 'Spin', '2025-02-06 07:00'),
    (21, 'akosua.m@example.com', 'Spin', '2025-02-06 07:00'),
    (22, 'efua.s@example.com', 'Spin', '2025-02-06 07:00'),
    (23, 'yaw.a@example.com', 'Spin', '2025-02-06 07:00'),
    (24, 'ama.d@example.com', 'Spin', '2025-02-06 07:00'),
    (25, 'kofi.a@example.com', 'Yoga', '2025-02-10 12:00'),
    (26, 'kwame.o@example.com', 'Yoga', '2025-02-10 12:00'),
    (27, 'yaw.a@example.com', 'Yoga', '2025-02-10 12:00'),
    (28, 'efua.s@example.com', 'Yoga', '2025-02-10 12:00'),
    (29, 'akosua.m@example.com', 'Yoga', '2025-02-10 12:00'),
    (30, 'yaa.b@example.com', 'Spin', '2025-02-11 18:00'),
    (31, 'nana.a@example.com', 'Spin', '2025-02-11 18:00'),
    (32, 'yaw.a@example.com', 'Strength', '2025-02-12 07:00'),
    (33, 'efua.s@example.com', 'Strength', '2025-02-12 07:00'),
    (34, 'yaa.b@example.com', 'HIIT', '2025-02-13 12:00'),
    (35, 'nana.a@example.com', 'HIIT', '2025-02-13 12:00'),
    (36, 'efua.s@example.com', 'HIIT', '2025-02-13 12:00'),
    (37, 'kofi.a@example.com', 'HIIT', '2025-02-13 12:00'),
    (38, 'ama.d@example.com', 'HIIT', '2025-02-13 12:00'),
    (39, 'ama.d@example.com', 'Pilates', '2025-02-14 18:00'),
    (40, 'kwame.o@example.com', 'Pilates', '2025-02-14 18:00'),
    (41, 'esi.q@example.com', 'Pilates', '2025-02-14 18:00'),
    (42, 'nana.a@example.com', 'Pilates', '2025-02-14 18:00'),
    (43, 'efua.s@example.com', 'Pilates', '2025-02-14 18:00'),
    (44, 'akosua.m@example.com', 'Strength', '2025-02-17 18:00'),
    (45, 'nana.a@example.com', 'Strength', '2025-02-17 18:00'),
    (46, 'ama.d@example.com', 'Strength', '2025-02-17 18:00'),
    (47, 'efua.s@example.com', 'Strength', '2025-02-17 18:00'),
    (48, 'kwame.o@example.com', 'Strength', '2025-02-17 18:00'),
    (49, 'kofi.a@example.com', 'HIIT', '2025-02-18 07:00'),
    (50, 'efua.s@example.com', 'HIIT', '2025-02-18 07:00'),
    (51, 'kwame.o@example.com', 'HIIT', '2025-02-18 07:00'),
    (52, 'yaa.b@example.com', 'HIIT', '2025-02-18 07:00'),
    (53, 'efua.s@example.com', 'Pilates', '2025-02-19 12:00'),
    (54, 'nana.a@example.com', 'Pilates', '2025-02-19 12:00'),
    (55, 'akosua.m@example.com', 'Pilates', '2025-02-19 12:00'),
    (56, 'esi.q@example.com', 'Pilates', '2025-02-19 12:00'),
    (57, 'efua.s@example.com', 'Yoga', '2025-02-20 18:00'),
    (58, 'esi.q@example.com', 'Yoga', '2025-02-20 18:00'),
    (59, 'yaw.a@example.com', 'Yoga', '2025-02-20 18:00'),
    (60, 'nana.a@example.com', 'Yoga', '2025-02-20 18:00'),
    (61, 'akosua.m@example.com', 'Spin', '2025-02-21 07:00'),
    (62, 'nana.a@example.com', 'Spin', '2025-02-21 07:00'),
    (63, 'yaw.a@example.com', 'Spin', '2025-02-21 07:00'),
    (64, 'esi.q@example.com', 'Pilates', '2025-02-24 07:00'),
    (65, 'yaa.b@example.com', 'Pilates', '2025-02-24 07:00'),
    (66, 'efua.s@example.com', 'Pilates', '2025-02-24 07:00'),
    (67, 'kofi.a@example.com', 'Pilates', '2025-02-24 07:00'),
    (68, 'yaw.a@example.com', 'Pilates', '2025-02-24 07:00'),
    (69, 'kwame.o@example.com', 'Pilates', '2025-02-24 07:00'),
    (70, 'akosua.m@example.com', 'Yoga', '2025-02-25 12:00'),
    (71, 'ama.d@example.com', 'Yoga', '2025-02-25 12:00'),
    (72, 'nana.a@example.com', 'Yoga', '2025-02-25 12:00'),
    (73, 'esi.q@example.com', 'Yoga', '2025-02-25 12:00'),
    (74, 'kwame.o@example.com', 'Yoga', '2025-02-25 12:00'),
    (75, 'efua.s@example.com', 'Yoga', '2025-02-25 12:00'),
    (76, 'kofi.a@example.com', 'Spin', '2025-02-26 18:00'),
    (77, 'yaa.b@example.com', 'Spin', '2025-02-26 18:00'),
    (78, 'nana.a@example.com', 'Spin', '2025-02-26 18:00'),
    (79, 'yaa.b@example.com', 'Strength', '2025-02-27 07:00'),
    (80, 'efua.s@example.com', 'Strength', '2025-02-27 07:00'),
    (81, 'yaw.a@example.com', 'Strength', '2025-02-27 07:00'),
    (82, 'akosua.m@example.com', 'Strength', '2025-02-27 07:00'),
    (83, 'nana.a@example.com', 'Strength', '2025-02-27 07:00'),
    (84, 'kojo.a@example.com', 'Yoga', '2025-01-20 07:00'),
    (85, 'abena.o@example.com', 'Yoga', '2025-01-20 07:00'),
    (86, 'akosua.m@example.com', 'Strength', '2025-02-07 12:00'),
    (87, 'kwame.o@example.com', 'Strength', '2025-02-07 12:00'),
    (88, 'yaa.b@example.com', 'Strength', '2025-02-07 12:00'),
    (89, 'kofi.a@example.com', 'Strength', '2025-02-07 12:00'),
    (90, 'efua.s@example.com', 'Strength', '2025-02-07 12:00'),
    (91, 'nana.a@example.com', 'Strength', '2025-02-07 12:00'),
    (92, 'ama.d@example.com', 'Strength', '2025-02-07 12:00'),
    (93, 'yaw.a@example.com', 'Strength', '2025-02-07 12:00')
     ) AS v (csv_id, email, class_name, starts_at)
JOIN member        m  ON m.email = v.email
JOIN class_type    ct ON ct.name = v.class_name
JOIN class_session cs ON cs.class_type_id = ct.class_type_id
                     AND cs.starts_at = v.starts_at::timestamptz
ORDER BY v.csv_id;

-- Every booking has at least one audit row (A15). Migrated bookings get a
-- CREATED row by "Legacy import" at booked_at.
INSERT INTO booking_audit (booking_id, action, changed_by, changed_at)
SELECT b.booking_id, 'CREATED', s.staff_id, b.booked_at
FROM booking b
JOIN staff s ON s.full_name = 'Legacy import';

-- Notes from the export, once per member instead of once per booking row (A17).
-- The real date is unknown, so the assumed start date is used.
INSERT INTO member_note (member_id, note_text, created_by, created_at)
SELECT m.member_id, v.note_text, s.staff_id, TIMESTAMPTZ '2025-01-01 00:00'
FROM (VALUES
        ('akosua.m@example.com', 'Knee injury, avoid high-impact moves'),
        ('esi.q@example.com',    'Asthma, keep inhaler nearby'),
        ('yaw.a@example.com',    'Wants to lose 5 kg'),
        ('nana.a@example.com',   'Pregnant, cleared by doctor for gentle classes'),
        ('yaa.b@example.com',    'Training for a 10k in April'),
        ('kofi.a@example.com',   'Prefers morning classes')
     ) AS v (email, note_text)
JOIN member m ON m.email = v.email
JOIN staff  s ON s.full_name = 'Legacy import';

COMMIT;
