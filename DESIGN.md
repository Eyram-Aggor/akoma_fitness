# Akoma Fitness Studio: Design Rationale

Axx = ambiguity log entry in [MODEL.md](MODEL.md). The schema is in `sql/01_schema.sql`.

## 1. Key modelling and normalisation decisions

- **Split the export into entities.** The bookings export repeats member, class, trainer,
  plan and notes on every row. Each fact is now stored once in its own table
  (`member`, `class_type`, `class_session`, `trainer`, `plan`, `member_note`), so a change
  is made in one place and cannot drift.
- **Class type vs class session (A1, A2, A6).** Q1 asks about each occurrence, so a session
  carries its own start time, trainer and capacity; the type only holds the name.
- **Resolve the many-to-many relationships.** `booking` links member and session;
  `membership` links member and plan over time.
- **3NF: store nothing that can be derived.**
  - The plan on a booking is derived from `membership` by date, not copied onto the
    booking (A10). The export shows why: it gives Kwame's *current* plan on bookings made
    before he changed it.
  - The current price is the latest `plan_price_history` row (A11).
  - Booked places are counted from `booking`, never stored (A21).
- **Keys.** Surrogate `bigint` identity keys everywhere. Email is a unique candidate key,
  compared ignoring case, not the PK: emails change and the data already has two spellings
  of one (A5, A20).
- **Constraints in the database, not the application.**
  - One booking per member per session (A22): unique key.
  - No overlapping plans for a member (A23): exclusion constraint, so Q5 always has one answer.
  - Value rules (capacity > 0, price >= 0, status and mode lists): CHECK constraints.
  - Every FK is `ON DELETE RESTRICT`, so no history can be removed by a cascade.
- **Capacity: trigger, not a counter column (A21).** A CHECK cannot count rows in another
  table. The trigger locks the session row, counts BOOKED rows and refuses the booking that
  would overfill it, so two people racing for the last place are served one after the other.
  A stored `booked_count` with a CHECK was rejected because it duplicates a countable value
  (breaks 3NF) and must be kept in step on every change. A second trigger stops capacity
  being cut below the places already booked. The rule is shown working in
  `sql/03_capacity_demo.sql` (A4).
- **History is never lost.**
  - Plans over time: `membership` with `valid_from` / `valid_to` (A8, A23).
  - Prices over time: `plan_price_history` with who and when (A11, A27).
  - Bookings are cancelled, never deleted; rebooking reactivates the row (A15, A28).
    Every create, cancel and rebook writes a `booking_audit` row.
  - "Who" is always a `staff` FK, not free text (A13, A25, A26).
- **JDBC "delete" for bookings is deliberate.** Because bookings are history, the booking
  DAO's delete is `cancel` and its update is `cancel` / `rebook`, each committed with its
  audit row in one transaction. `member` has a real delete, which the database refuses
  once the member has any history. See `java/README.md`.
- **Left out on purpose:** payments and pack balances (A14, A19). No question needs them.

## 2. Taking on virtual classes without a rebuild

- `class_session.delivery_mode` is `IN_PERSON` or `VIRTUAL`, default `IN_PERSON` (A7).
- A virtual class is just another session: same booking table, same one-booking-per-member
  rule and the same capacity trigger (a virtual class still has a limit).
- Capacity is per session (A2), so a virtual session can hold a different number
  without any schema change.
- Every business question works unchanged; filtering or grouping by `delivery_mode` is
  one extra condition.
- If virtual classes later need a join link, that is one nullable column on
  `class_session`, added with `ALTER TABLE`; no existing table or query changes.

## 3. Free-form member notes: relational database or document store?

**Recommendation: keep them in the relational database, in the `member_note` table (A16, A17).**

- **Small and simple.** A note is a few lines of text. A `text` column holds free-form
  content fine; there is no varied, nested structure that needs a document model.
- **Tied to relational data.** Every note belongs to a member and records who wrote it
  (`created_by` -> `staff`). Foreign keys keep both honest, which a separate store
  cannot enforce.
- **History built in.** One dated row per note keeps how injuries and goals change,
  instead of one overwritten blob.
- **One system to run.** A second database means another thing to run, back up and keep in
  sync. That is too much for a small studio.
- **Sensitive data.** Injuries are health data. One database means one place for access
  control and backups.
- **When to reconsider.** If notes grow into rich, structured documents (assessments,
  attachments, per-goal tracking whose shape keeps changing) or need full-text search at
  scale. Even then, PostgreSQL's `jsonb` and full-text search come before a separate
  document store.

## 4. Improvement beyond the brief

- `sql/05_improvement.sql` adds the view `member_booking_history_v`: the full timeline
  of every booking, one row per audit event (created, cancelled, rebooked) with the staff
  member and time, alongside the member, class, trainer, plan at the time and that plan's
  price on the booking date. A cancel followed by a rebook shows as both steps.
- **Value to the business:** the owner's first complaint is that staff cannot reconstruct
  what happened when a member disputes a charge or a booking. Q4 shows one member's plan
  only; this view answers the full dispute (what, at what price, changed by whom, when)
  for any member with one parameterised `SELECT`, and finally reads back the price and
  audit history the schema stores.
- **Index:** the same script adds `booking_audit_booking_idx` on `booking_audit (booking_id)`.
  The view reads each booking's audit events by `booking_id`; without the index every
  lookup scans an audit table that grows with every create, cancel and rebook. It sits in
  `05` with the view it serves rather than in `01`.
