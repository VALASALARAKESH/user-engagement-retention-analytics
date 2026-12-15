# Technical review

The original four-table SQL, JSON and WebP are unchanged. The following is additional design guidance, not an assertion that these improvements were in the reference model.

| Issue | Recommendation |
|---|---|
| SUM(is_active) across dates | Use COUNT(DISTINCT stable user_id) for WAU/MAU; sum flags for user-days only. |
| Missing fact PK | Enforce unique date/version and validate date/business user uniqueness; consider stable user ID in fact or a dedicated enforcement mechanism. |
| SCD2 validity | Enforce non-overlap, at most one current version, valid intervals and stable signup attributes; validate no gaps for eligible days. Use timestamp boundaries if intraday version changes are required. |
| Filtering historical facts on is_current | Join the old dimension version to the current version by natural key for current-state attribution. |
| Rounded average duration | Add total duration and count of known-duration sessions for exact weighted averages. |
| Zero vs NULL | Counts/flags zero or false on verified inactive days; absent session times and mean duration remain NULL. |
| Daily snapshot eligibility | Generate only eligible days; add closure/deactivation history and source completeness status in production. |
| Cohort retention | Denominator is original unique signup users; deduplicate numerator across versions, include zero-retention periods, exclude incomplete/future periods. |
| Junk flags | 16 combinations; enforce unique combination. Flags measure participation, not exact action counts. |
| ISO week boundary | Original date dimension has week number and calendar year, not ISO week-year. Use explicit date windows or add ISO week-year. |
| ON DELETE CASCADE | Review accidental history deletion risk; optional migration changes to RESTRICT. Privacy deletion still requires a controlled workflow. |
| Canvas cardinalities | Logical SQL/JSON many-to-one relationships are correct; source screenshot labels appear reversed and are preserved. |
| Scale | Measure dense snapshot cost vs sparse facts plus eligibility spine; partition on reporting dates and use incremental recomputation. |
| SCD loader | Sample pre-seeds historical versions; automated change capture and transactional SCD2 loading remain future work. |

## Loading contract

Choose one day boundary (UTC here), one eligible identity per day, and one historical version per day. Deduplicate input event/session IDs. Aggregate independently before joining. Use a fixed version of the engagement-level rules. Backfill late data idempotently. Verify complete input partitions before interpreting absent activity as zero. Use row-level and aggregate reconciliation before publishing. The supplied SQL is PostgreSQL-oriented; the local validation adapts syntax for SQLite and does not test PostgreSQL extensions or production execution plans.
