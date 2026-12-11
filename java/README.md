# Akoma data-access layer (JDBC)

Plain Java 21 + the PostgreSQL JDBC driver; no frameworks. CRUD for two entities:
`member` and `booking`.

## Run the demo

1. Start PostgreSQL as in the project README and load `sql/01_schema.sql` then
   `sql/02_seed.sql` into a fresh database.
2. From this folder: `mvn compile exec:java`

Connection settings default to `localhost:5432`, user `postgres`, password `lab`.
Override with `AKOMA_DB_URL`, `AKOMA_DB_USER`, `AKOMA_DB_PASSWORD`.

## Layout

| Package | Concern |
|---|---|
| `model` | Records for rows and new-row requests, `BookingStatus` |
| `dao` | `MemberDao`, `BookingDao` interfaces |
| `dao.jdbc` | JDBC implementations (PreparedStatement, try-with-resources) |
| `db` | `DatabaseConfig`, `ConnectionProvider` and its DriverManager implementation |
| `exception` | `DataAccessException` and the two business refusals |
| `demo` | `AkomaDemo`, the runnable `main` |

## Design notes

- Bookings are history (MODEL.md A15), so "delete" is `cancel` and "update" is
  `cancel` / `rebook` (A28). Each write and its `booking_audit` row, naming the
  staff member, commit in one transaction.
- Capacity is enforced by the database trigger, not in Java. The DAO turns the
  trigger's refusal into `ClassFullException`.
- Deleting a member with any history is refused by `ON DELETE RESTRICT`; the DAO
  reports it as `RecordInUseException`.
