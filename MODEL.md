# Akoma Fitness Studio: Data Model

> Status: Conceptual ERD, logical ERD and ambiguity log done. The schema in `sql/01_schema.sql` maps the logical ERD one to one.

Reference date: **today = 2025-02-28**, "last month" = February 2025.

---

## 1. Conceptual ERD

Entities and relationships with cardinality only. Attributes and keys are in the logical ERD.

```mermaid
erDiagram
    MEMBER             ||--|{ MEMBERSHIP         : "holds"
    PLAN               ||--o{ MEMBERSHIP         : "is held through"
    PLAN               ||--|{ PLAN_PRICE_HISTORY : "is priced by"
    CLASS_TYPE         ||--o{ CLASS_SESSION      : "is scheduled as"
    TRAINER            ||--o{ CLASS_SESSION      : "leads"
    MEMBER             ||--o{ BOOKING            : "makes"
    CLASS_SESSION      ||--o{ BOOKING            : "receives"
    BOOKING            ||--|{ BOOKING_AUDIT      : "is changed via"
    MEMBER             ||--o{ MEMBER_NOTE        : "has"
    STAFF              ||--o{ MEMBERSHIP         : "records"
    STAFF              ||--o{ PLAN_PRICE_HISTORY : "records"
    STAFF              ||--o{ BOOKING_AUDIT      : "records"
    STAFF              ||--o{ MEMBER_NOTE        : "writes"
```

- `||` exactly one, `|{` one or more, `o{` zero or more.
- **BOOKING** resolves the many-to-many between MEMBER and CLASS_SESSION.
- **MEMBERSHIP** resolves the many-to-many between MEMBER and PLAN over time.
- Rules the diagram cannot show: capacity (A21), one booking per member per session (A22), no overlapping memberships (A23).

---

## 2. Logical ERD

Table and column names here are the names used in the DDL. `PK` primary key, `FK` foreign key, `UK` unique.
All primary keys are surrogate identity columns. Timestamps are `timestamptz`.

```mermaid
erDiagram
    member             ||--|{ membership         : "holds"
    plan               ||--o{ membership         : "is held through"
    plan               ||--|{ plan_price_history : "is priced by"
    class_type         ||--o{ class_session      : "is scheduled as"
    trainer            ||--o{ class_session      : "leads"
    member             ||--o{ booking            : "makes"
    class_session      ||--o{ booking            : "receives"
    booking            ||--|{ booking_audit      : "is changed via"
    member             ||--o{ member_note        : "has"
    staff              ||--o{ membership         : "records"
    staff              ||--o{ plan_price_history : "records"
    staff              ||--o{ booking_audit      : "records"
    staff              ||--o{ member_note        : "writes"

    member {
        bigint      member_id   PK
        varchar     full_name
        varchar     email       UK "unique ignoring case (A20)"
        varchar     phone       "optional"
    }
    plan {
        bigint      plan_id          PK
        varchar     name             UK "MONTHLY, CLASS_PACK, PAY_AS_YOU_GO"
        varchar     billing_unit     "MONTH, PACK or CLASS (A18)"
        int         classes_included "null unless PACK (A18)"
    }
    plan_price_history {
        bigint      plan_price_id  PK
        bigint      plan_id        FK "UK with effective_from"
        numeric     price_ghs      "numeric(8,2), >= 0"
        date        effective_from
        bigint      changed_by     FK "staff_id"
        timestamptz changed_at
    }
    membership {
        bigint      membership_id PK
        bigint      member_id     FK "periods never overlap (A23)"
        bigint      plan_id       FK
        date        valid_from
        date        valid_to      "null = current plan; exclusive end"
        bigint      changed_by    FK "staff_id"
        timestamptz changed_at
    }
    class_type {
        bigint      class_type_id    PK
        varchar     name             UK
    }
    trainer {
        bigint      trainer_id PK
        varchar     full_name
    }
    class_session {
        bigint      class_session_id PK
        bigint      class_type_id    FK
        bigint      trainer_id       FK
        timestamptz starts_at
        int         capacity         "> 0 (A2)"
        varchar     delivery_mode    "IN_PERSON or VIRTUAL (A7)"
    }
    booking {
        bigint      booking_id       PK
        bigint      member_id        FK "UK with class_session_id (A22)"
        bigint      class_session_id FK
        timestamptz booked_at        "(A9)"
        varchar     status           "BOOKED or CANCELLED (A3, A15)"
    }
    staff {
        bigint      staff_id  PK
        varchar     full_name
        varchar     role      "e.g. FRONT_DESK, OWNER"
    }
    booking_audit {
        bigint      booking_audit_id PK
        bigint      booking_id       FK
        varchar     action           "CREATED, CANCELLED or REBOOKED (A15, A28)"
        bigint      changed_by       FK "staff_id"
        timestamptz changed_at
    }
    member_note {
        bigint      member_note_id PK
        bigint      member_id      FK
        text        note_text
        bigint      created_by     FK "staff_id"
        timestamptz created_at
    }
```

### Why this is in 3NF

- Every non-key column depends only on its own table's key. Member, class and trainer details are stored once, not repeated on every booking as in the export.
- Nothing that can be derived is stored: the plan on a booking comes from `membership` by date (A10), the current price is the latest `plan_price_history` row (A11), and booked counts are counted from `booking`.
- The capacity rule (A21) is enforced by a trigger that counts bookings, so no booked count is stored.

### The 5 questions walked through the model

| Question | Path through the model |
|---|---|
| Q1. How full was each class in February? | `class_session` (February `starts_at`) LEFT JOIN `booking` (status BOOKED), count per session ÷ `capacity`; `class_type` for the name. Sessions with no bookings keep a count of 0. |
| Q2. Most booked trainers in February | `trainer` → `class_session` (February `starts_at`) → `booking` (BOOKED), count and rank per trainer. |
| Q3. Members with no booking in the last 30 days | `member` with no BOOKED `booking` whose `class_session.starts_at` falls in the 30 days up to 2025-02-28 (date filter in the join condition or a NOT EXISTS, so the outer join is kept). Members who never booked are included (A12, A24). |
| Q4. Kwame Owusu's booking history | `member` (by email) → `booking` → `class_session` → `class_type`, plus `membership` where `valid_from <= booked_at` and (`valid_to` is null or `booked_at < valid_to`) → `plan` (A9, A10). |
| Q5. Yaa Boateng's plan on 2025-02-01 | `member` → `membership` where `valid_from <= '2025-02-01'` and (`valid_to` is null or `valid_to > '2025-02-01'`) → `plan` (A8, A23). |

---

## 3. History and audit

Nothing that matters to a dispute is lost: business rows are never deleted, and every change is kept as a history or audit row.

| Need from the brief | Where the model keeps it |
|---|---|
| Which plan a member was on at any past date | MEMBERSHIP: one row per plan period, with valid_from / valid_to (A8, A10, A23) |
| What a plan cost at any past date, and who changed the price and when | PLAN_PRICE_HISTORY: one row per price, with effective_from, changed_by, changed_at (A11) |
| A member's full booking history | BOOKING rows are cancelled, never deleted (A15) |
| Who changed a booking and when | BOOKING_AUDIT: one row per create, cancel or rebook, with staff and time (A15, A28) |
| "Who" is a real person, not free text | STAFF, referenced by every change record (A13, A25, A26) |

---

## 4. Ambiguity log

Each entry: what was unclear, the decision taken, and why.

| # | Unclear point | Decision | Why |
|---|---|---|---|
| A1 | What counts as "a class": the type (Yoga) or one scheduled occurrence? | Split into **Class type** and **Class session**. | Q1 asks about each *session*; type-level data (name) would repeat per session otherwise (3NF). |
| A2 | Where does capacity belong? | On **Class session**. | A virtual or moved session may hold a different number; the capacity rule (A21) is checked per session. |
| A3 | How is "overbooked" counted when bookings are cancelled? | Only bookings with status BOOKED count toward capacity. | A cancelled spot is free again; counting it would wrongly block bookings. |
| A4 | Which of the 9 Strength 2025-02-07 bookings is the overflow? | Reject the last one received, by booking id (id 94, Esi Quaye). It is left out of the seed script with a comment, and inserting it is shown failing as a demonstration of the capacity rule (A21). | Booking ids are the only ordering signal available. First come, first served. |
| A5 | Is the uppercase-email row a different member? | No. Same name and phone; treat emails case-insensitively (A20) and drop booking 95 as a duplicate of booking 6 (A22). | Two members with one email would break identity and the Q4 history. |
| A6 | Does a trainer belong to a class type or to a session? | To the **session**. | Substitutes happen; Q2 ranks trainers by the sessions they actually led. |
| A7 | How will virtual classes fit? | delivery_mode on Class session (IN_PERSON / VIRTUAL); same booking and capacity rules apply. | Takes the coming change with no rebuild. A virtual class still has a limit (trainer attention, platform seats). |
| A8 | When did each member start their first plan? | Seed initial memberships from a fixed assumed date (2025-01-01) using the plan before any logged change, or the current plan if none. | Data gives no join date; a documented assumption keeps Q5 answerable. Example: Yaa Boateng on 2025-02-01 = MONTHLY. |
| A9 | "The plan he was on **when he made it**": booking time or class time? | Store **booked_at** on Booking and use it. For seed data, booked_at is unknown, so assume it equals the class start time. | The brief says "when he made it". The assumption is the closest data we have and is documented. |
| A10 | The bookings export only shows each member's *current* plan. Store the plan on each booking? | No. Derive it by joining Booking.booked_at to Membership valid_from/valid_to. | The export is wrong for the past: Kwame shows MONTHLY on 3 and 4 Feb but moved from PAY_AS_YOU_GO on 10 Feb. Storing the plan per booking also duplicates Membership history (3NF) and can drift. |
| A11 | "When a price is changed" implies price history that the CSV lacks. | **Plan price history** with effective_from, changed_by, changed_at. Current price = latest effective row. | Old charges must be explainable at the old price; satisfies the audit need. |
| A12 | "Quietly stopped coming": attendance or bookings? | Use **bookings** (no attendance data exists). Cancelled bookings do not count as activity. | Q3 is defined in terms of bookings; attendance can be added later. |
| A13 | `changed_by` is free text ("Front desk (Esi)", "Owner"). Who is it, and is Esi the member Esi Quaye? | A **Staff** entity, referenced by every change record. Staff is not linked to Member. | Free text cannot be trusted for "who changed it". Linking staff to members adds complexity no question needs. |
| A14 | Disputed *charges*: do we model payments? | No payments table. A charge is explained by booking + plan at that time + price at that time. | No question needs payment data; avoids overengineering. |
| A15 | What does "a booking is changed" mean? | Bookings are created or cancelled (moving = cancel + new booking). Each event writes a Booking audit row with staff and time. Rebooking the same session is covered in A28. | Booking rows are never deleted, and every status change is kept in `booking_audit`, so the full history can be rebuilt. |
| A16 | Do free-form notes belong in this database? | Draft: yes, in a separate **Member note** table (one row per note, with author and date), not as a column on Member. Final recommendation goes in the design rationale. | Notes are tied to a member and contain health data that needs the same access control. Volume and structure are small. |
| A17 | Are notes one blob or many entries? | Many dated entries. The export's notes are seeded once per member, dated 2025-01-01 as their real date is unknown (same assumption as A8). | Injuries and goals change; dated entries keep history. The export repeats the same note on every booking row, which a separate table removes. |
| A18 | Billing units differ per plan. | Plan stores billing_unit (MONTH / PACK / CLASS) and classes_included (nullable, 10 for CLASS_PACK). | Keeps one Plan table without mixing units into the price. |
| A19 | Do pack/pay-as-you-go balances limit booking? | Not enforced. | Not asked for; would need payment modelling (A14). |
| A20 | Should email be Member's primary key? | No. Surrogate member_id is the PK; email is a unique candidate key (case-insensitive, so `KWAME.O@` and `kwame.o@` are one member). | Emails change and every FK would have to follow; the data already shows two spellings of one email. A small stable integer keeps FKs simple. |
| A21 | Where is "a class can never be overbooked" enforced? | In the database: BOOKED rows per session can never exceed its capacity. A trigger on `booking` locks the session row (`SELECT ... FOR UPDATE`), counts its BOOKED rows and refuses the booking that would overfill it. A second trigger refuses cutting a session's capacity below the places already booked. | The brief says it cannot be left to the application, and the data already breaks it (Strength 2025-02-07, 9 bookings for 8 places, see A4). A CHECK cannot count rows in another table. The row lock makes two bookings for the last place run one after the other, so the second is refused (relies on PostgreSQL's default READ COMMITTED isolation). A stored counter with a CHECK was rejected: it duplicates a value that can be counted (3NF). |
| A22 | Can a member book the same session twice? | No. One booking per member per session. | The data has a duplicate (booking 95, see A5); a second spot for one person would also eat into capacity. |
| A23 | Can a member be on two plans at once? | No. A member's membership periods never overlap; exactly one plan applies at any date. | Q5 ("which plan on a given date") must have a single answer. |
| A24 | The data has no member who never booked and no session nobody booked. | Seed at least one of each. | Q1 and Q3 must include them; without seed rows the outer joins cannot be tested. |
| A25 | Who makes changes to plans, prices and bookings? | Staff only. `changed_by` on `membership`, `plan_price_history` and `booking_audit`, and `created_by` on `member_note`, is a required FK to `staff`. | `plan_changes.csv` shows every change made by staff ("Front desk (Esi)", "Owner"); the brief gives no sign of members changing records themselves. |
| A26 | The CSVs do not say who created the original memberships, prices, bookings or notes. | Seed a staff row "Legacy import" (role LEGACY_IMPORT) as `changed_by` (or `created_by` for notes) on those rows. The 3 rows in `plan_changes.csv` map to real staff rows: "Esi" (FRONT_DESK) and "Owner" (OWNER). | Keeps these columns NOT NULL, so every record still answers "who", and makes migrated data easy to tell apart from real changes. |
| A27 | `plans.csv` gives prices with no date. | Seed each price with `effective_from` 2025-01-01, recorded by "Legacy import" (A26). | Matches the assumed start of the first memberships (A8), so every booking in the data has a price in force. |
| A28 | A member cancels, then wants the same session again, but only one booking per member per session is allowed (A22). | Reactivate the cancelled row: status goes back to BOOKED and booked_at is set to the rebooking time. `booking_audit` keeps both events (CANCELLED, then REBOOKED) with staff and time. | Keeps A22 and the capacity count simple, and loses no history: the audit rows show the full sequence. |
