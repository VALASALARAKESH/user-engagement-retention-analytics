# User Engagement & Retention Analytics

A dimensional data modeling project for social media and digital product analytics. The model supports daily, weekly and monthly active users, calendar-month signup cohort retention, feature adoption, session analytics and historical user segmentation.

**Status:** Reference architecture and tested local SQL demonstration. No live warehouse, streaming ingestion, production ETL, dashboard deployment or scale benchmark is claimed.

## Original data model

![Original User Engagement & Retention Analytics ERD, transparent PNG](assets/erd.png)

The supplied SQL and editable JSON are preserved byte-for-byte. The PNG retains the original image dimensions, layout, labels, and lines; only background pixels and the Saved badge were made transparent. The original WebP is included. Some original canvas cardinality labels appear reversed; the logical relationships are many fact rows to one dimension row, as defined by SQL and JSON. The original diagram is not a corrected redraw.

```mermaid
erDiagram
    DIM_DATE ||--o{ FACT_DAILY_USER_ENGAGEMENT : date
    DIM_USER ||--o{ FACT_DAILY_USER_ENGAGEMENT : user_version
    DIM_ENGAGEMENT_JUNK ||--o{ FACT_DAILY_USER_ENGAGEMENT : flags
```

## Business problem and requirements

Product teams need to understand whether visitors return, which features they adopt, how session behavior changes and whether free/premium users differ. The design targets millions of users, but the sample is deliberately small. Keep inactive days to distinguish zero usage from missing data; only generate rows for eligible users from signup through the applicable observation period. Account closure/eligibility history would be required in production; the original schema has no closure attribute.

| Table | Grain | Columns |
|---|---|---:|
| fact_daily_user_engagement | One eligible business user per UTC calendar day | 9 |
| dim_date | One date | 10 |
| dim_user | One historical user version | 10 |
| dim_engagement_junk | One combination of four flags | 6 |

The fact table contains date, user version and engagement junk foreign keys; is_active, session_count, total_actions, avg_session_duration_seconds, first_session_time and last_session_time. There are 35 columns and three foreign keys across four tables. The original fact has no primary key. Optional PostgreSQL constraints are provided separately.

## Logical data flow (proposed)

```mermaid
flowchart TD
    A[Activity logs] --> E[Daily action aggregation]
    B[Session records] --> F[Daily session aggregation]
    C[User profiles and change history] --> U[SCD2 user dimension]
    D[Calendar dates] --> G[Eligible user-day spine]
    U --> G
    E --> H[Left join aggregates to spine]
    F --> H
    G --> H
    H --> J[Resolve junk dimension and historical user keys]
    J --> K[Validate and publish daily snapshot]
    K --> L[Product analytics and retention dashboards]
```

Aggregate activity and sessions independently by user/date before joining to avoid multiplying events. Use event IDs and session IDs to deduplicate upstream; these are not retained in this aggregate model. For this example, activity means at least one qualifying session, sessions are attributed by start date in UTC, and each date uses one user version valid for that day. Zero-fill missing counts and flags only after confirming the day is complete; keep unknown duration and session times NULL on inactive days. A production pipeline must distinguish truly inactive users from missing or delayed source data. Rebuild affected daily partitions deterministically after late events or dimension corrections.

## Historical tracking: SCD Type 2

`user_id` is the stable identity; `user_dim_key` identifies a version. Use half-open validity periods `[effective_date, end_date)`, with NULL end for the current row. On a change, expire the old version and insert a new one atomically. Facts reference the version valid on the snapshot date. For current-tier reporting, join the historical version to the current row using `user_id` rather than filtering historical rows by `is_current`. The sample demonstrates a tier upgrade and country change. An automated SCD2 loader is not included.

## Junk dimension

The four Boolean flags (like, share, comment, create) give 2^4 = 16 possible combinations. The sample seeds all 16. `engagement_level` is a demonstration classification based on the number of distinct action types, not their frequency: none=0, light=1, moderate=2, heavy=3 or 4. A user may have an active session without doing any of these actions. Count flag-true user-days or distinct users; flags cannot reveal exact per-feature action counts.

## Metric definitions

| Metric | Definition |
|---|---|
| DAU | Distinct active stable user IDs on a date |
| WAU | Distinct active stable user IDs in a defined seven-day period |
| MAU | Distinct active stable user IDs in a calendar month |
| Active user-days | Sum of daily active indicators over dates |
| Calendar-month retention | Distinct active cohort members in target month / distinct signup cohort members |
| Stickiness | Mean daily DAU over a complete calendar month / distinct MAU |
| Feature adoption | Distinct users with a corresponding true flag in the period |
| Sessions/actions | Sum counts across eligible user-days |
| Weighted session duration | Sum(daily average × daily session count) / sum(session count), among known durations |

Never sum DAU across days to obtain WAU/MAU. Count stable `user_id`, not version keys. Cohort denominators are fixed original signup counts (not active users in signup month), and only fully observed months should be reported. This is calendar-month retention, not exact day-N or rolling retention. Averages are non-additive; daily averages rounded to two decimals give an approximation of the overall session-weighted average. For exact results, add total session duration (and count of sessions with known durations). Do not average average values unweighted.

### Cohort retention SQL example

The full query in `sql/analytics_queries.sql` builds a cohort/month grid, retains zero-activity cohorts, and deduplicates users across SCD versions. Sample results:

| Signup cohort | January 2026 | February 2026 | March 2026 |
|---|---:|---:|---:|
| January (3 users) | 100% | 66.67% | 66.67% |
| February (1 user) | — | 100% | 100% |

## Local demonstration

All sample data is fictional. It covers every day from 2026-01-01 through 2026-03-31, with four users and six historical versions. Email addresses use the reserved `example.invalid` domain. There are 323 daily snapshots, 13 active user-days, 310 inactive user-days, 15 sessions, 16 junk combinations, and three distinct active users in each month. The weighted average session duration is 182 seconds. These are fixture results, not real product metrics.

```bash
python src/generate_sample.py
python tests/validate.py
```

Python 3 standard library only. The validation runner uses in-memory SQLite, adapting the original PostgreSQL foreign key syntax to inline constraints without changing the source file. It executes 10 queries, 13 quality checks, and 3 negative tests. Results are stored in `docs/local-validation.json`. The optional PostgreSQL migration has not been executed.

## PostgreSQL setup

Create an empty database called `engagement_demo` and run:

```bash
psql -v ON_ERROR_STOP=1 --single-transaction -d engagement_demo -f sql/schema.sql -f sql/sample_data.sql
psql -v ON_ERROR_STOP=1 -d engagement_demo -f sql/analytics_queries.sql
psql -v ON_ERROR_STOP=1 -d engagement_demo -f sql/quality_checks.sql
```

Load the fixture only once into an empty database. To regenerate, use a new empty database rather than appending duplicates. The quality checks must all return zero. See `sql/optional_hardening_postgresql.sql` for optional constraints (review privileges, generated FK names and existing data before running). This SQL is a recommended deployment target, not a tested PostgreSQL installation.

## Repository contents

```text
assets/erd.png                       Original layout, transparent background
assets/erd-original.webp             Unedited source image
model/schema.json                    Original editable model
sql/schema.sql                       Original SQL DDL
sql/sample_data.sql                  Reproducible synthetic fixture
sql/analytics_queries.sql            Ten analytical queries
sql/quality_checks.sql               Thirteen quality checks
sql/optional_hardening_postgresql.sql Optional constraints
src/generate_sample.py               Sample snapshot generator
tests/validate.py                    Local validation runner
docs/technical-review.md             Modeling trade-offs and production improvements
docs/local-validation.json           Actual validation output
```

## Scale and operations

One million eligible users imply about 365 million snapshot rows per non-leap year. At 10 million users that becomes 3.65 billion. Dense snapshots simplify denominators but can be expensive. A sparse activity fact with a reliable eligible-user calendar is an alternative if storage or refresh cost dominates. Evaluate date partitioning, columnar storage, incremental processing and materialized aggregates based on measured query patterns. Avoid treating daily counts or approximate sketches as exact monthly distinct counts. Use partition completeness checks, point-in-time joins and correction policies before publishing metrics. Treat emails and location as personal data; restrict access and implement governed retention/deletion.

## Reference and attribution

Based on the user-supplied *User Engagement & Retention Analytics* modeling challenge, solution walkthrough, original SQL, JSON and ERD. Additional synthetic data, tests and documentation are portfolio demonstration material. The reference is not a claim about any specific social media company's internal systems. Verify the original materials' redistribution rights before making the repository public. No license is asserted over supplied third-party materials.
