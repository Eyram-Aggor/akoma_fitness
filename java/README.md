# Akoma data-access layer (JDBC)

Plain Java 21 + the PostgreSQL JDBC driver; no frameworks. CRUD for two entities:
`member` and `booking`.

## Run the tests and the demo

1. Start PostgreSQL as in the project README and load `sql/01_schema.sql` then
   `sql/02_seed.sql` into the `akoma` database.
2. Tests, from this folder: `mvn test`. They need only the schema: each test creates
   its own rows in one transaction and rolls it back, so nothing is left behind.
3. Demo, from this folder: `mvn compile exec:java`. It finds the seed rows it uses by
   name and start time, and can be run any number of times.

Connection settings default to `jdbc:postgresql://localhost:5432/akoma`, user `postgres`,
password `lab`. Override with `AKOMA_DB_URL`, `AKOMA_DB_USER`, `AKOMA_DB_PASSWORD`.
The default password is for the local lab container only: it is refused for any
database that is not on `localhost`.

## Layout

| Package | Concern |
|---|---|
| `model` | Records for rows and new-row requests, `BookingStatus` |
| `dao` | `MemberDao`, `BookingDao` interfaces |
| `dao.jdbc` | JDBC implementations (PreparedStatement, try-with-resources) |
| `db` | `DatabaseConfig`, `ConnectionProvider` and its DriverManager implementation |
| `exception` | `DataAccessException` and the two business refusals |
| `demo` | `AkomaDemo`, the runnable `main`, and `SeedLookup`, which finds seed rows by natural key |

## Design notes

- Bookings are history (MODEL.md A15), so "delete" is `cancel` and "update" is
  `cancel` / `rebook` (A28). Each write and its `booking_audit` row, naming the
  staff member, commit in one transaction.
- Capacity is enforced by the database trigger, not in Java. The DAO turns the
  trigger's refusal (its own SQLSTATE, `AK001`) into `ClassFullException`.
- Deleting a member with any history is refused by `ON DELETE RESTRICT`; the DAO
  reports it as `RecordInUseException`.
