# Akoma Fitness Studio: Data and Business Questions

Starter materials for the **Database Fundamentals** applied lab. Read the lab brief
alongside these files; it explains the business and how your work is assessed.
There is no starter code: you design and build the database from the brief.

## Submission: where everything is

| Deliverable | File |
|---|---|
| ERD and ambiguity log | [MODEL.md](MODEL.md) |
| Schema (DDL) | [sql/01_schema.sql](sql/01_schema.sql) |
| Seed data | [sql/02_seed.sql](sql/02_seed.sql) |
| Capacity rule demo | [sql/03_capacity_demo.sql](sql/03_capacity_demo.sql) |
| SQL answers to the business questions | [sql/04_business_questions.sql](sql/04_business_questions.sql) |
| Java data-access layer and demo | [java/](java/README.md) |
| Design rationale | [DESIGN.md](DESIGN.md) |
| Improvement beyond the brief | [sql/05_improvement.sql](sql/05_improvement.sql), justified in [DESIGN.md](DESIGN.md#4-improvement-beyond-the-brief) |

### Run order

1. Start PostgreSQL (see "Setting up PostgreSQL" below) and create the `akoma` database:
   `docker exec labdb createdb -U postgres akoma`.
2. Run the scripts against it in order: `sql/01_schema.sql`, `sql/02_seed.sql`,
   `sql/03_capacity_demo.sql`, `sql/04_business_questions.sql`, `sql/05_improvement.sql`
   (e.g. `psql -h localhost -U postgres -d akoma -f sql/01_schema.sql`).
3. Run the Java tests and demo: from `java/`, `mvn test`, then `mvn compile exec:java`
   (details in [java/README.md](java/README.md)). The demo adds a member each run, so
   run the queries in step 2 before it to see the answers for the seed data alone.

## What you are given

- `data/class_bookings.csv`, `data/plans.csv`, `data/plan_changes.csv`: today's records.
- `BUSINESS_QUESTIONS.md`: the questions your database and SQL must answer, and the
  rule it must enforce. Your schema and queries are checked against it.

The files are exports from how the business keeps its records today. They are messy
on purpose. Read them before you design anything: they show what goes wrong when the
data lives this way.

## Setting up PostgreSQL

The lab uses **PostgreSQL**. The quickest setup is Docker:

```bash
docker run --name labdb -e POSTGRES_PASSWORD=lab -p 5432:5432 -d postgres:17
```

Then connect with any client (psql, IntelliJ's database tool, DBeaver) to
`localhost:5432`, user `postgres`, password `lab`. Load the CSV files with your
client's import tool or with `\copy` in psql.

## What you hand in

See the lab brief for the full list. In short:

1. **MODEL.md**, committed before you write any schema: your draft ERD and your
   ambiguity log. Your reviewer reads it, and when it was committed, in the live review.
2. Your schema (DDL) and seed-data scripts. Your constraints must make an overbooked class impossible.
3. Your SQL answers to every question in `BUSINESS_QUESTIONS.md`, each with a one-line note.
4. A Java data-access layer over JDBC for two of your entities, with full create, read,
   update and delete and a small runnable demo. Every query must use parameters: never
   build SQL by pasting values into a string.
5. Your design rationale and one improvement beyond the brief.
