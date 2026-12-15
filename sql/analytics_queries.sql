-- Q1: Daily active users (including days with zero active users)
SELECT d.calendar_date, COUNT(DISTINCT CASE WHEN f.is_active THEN u.user_id END) AS dau
FROM dim_date d LEFT JOIN fact_daily_user_engagement f ON d.date_dim_key=f.date_dim_key
LEFT JOIN dim_user u ON f.user_dim_key=u.user_dim_key
GROUP BY d.calendar_date ORDER BY d.calendar_date;

-- Q2: Weekly active users, fixed seven-day UTC reporting period (Mar 1-7)
SELECT COUNT(DISTINCT u.user_id) AS wau
FROM fact_daily_user_engagement f JOIN dim_user u ON f.user_dim_key=u.user_dim_key
JOIN dim_date d ON f.date_dim_key=d.date_dim_key
WHERE f.is_active AND d.calendar_date BETWEEN '2026-03-01' AND '2026-03-07';

-- Q3: Monthly active users; stable natural ID across SCD versions
SELECT d.year, d.month, COUNT(DISTINCT CASE WHEN f.is_active THEN u.user_id END) AS mau
FROM dim_date d LEFT JOIN fact_daily_user_engagement f ON d.date_dim_key=f.date_dim_key
LEFT JOIN dim_user u ON f.user_dim_key=u.user_dim_key
GROUP BY d.year,d.month ORDER BY d.year,d.month;

-- Q4: Average calendar-day DAU / MAU for each complete month
WITH daily AS (
 SELECT d.year,d.month,d.calendar_date,COUNT(DISTINCT CASE WHEN f.is_active THEN u.user_id END) AS dau
 FROM dim_date d LEFT JOIN fact_daily_user_engagement f ON d.date_dim_key=f.date_dim_key
 LEFT JOIN dim_user u ON f.user_dim_key=u.user_dim_key GROUP BY d.year,d.month,d.calendar_date
), monthly AS (
 SELECT d.year,d.month,COUNT(DISTINCT CASE WHEN f.is_active THEN u.user_id END) AS mau
 FROM dim_date d LEFT JOIN fact_daily_user_engagement f ON d.date_dim_key=f.date_dim_key
 LEFT JOIN dim_user u ON f.user_dim_key=u.user_dim_key GROUP BY d.year,d.month
)
SELECT m.year,m.month,ROUND(AVG(1.0*d.dau),4) AS avg_dau,m.mau,
 ROUND(100.0*AVG(1.0*d.dau)/NULLIF(m.mau,0),2) AS stickiness_pct
FROM monthly m JOIN daily d ON m.year=d.year AND m.month=d.month
GROUP BY m.year,m.month,m.mau ORDER BY m.year,m.month;

-- Q5: Calendar-month signup cohort retention; any active day in month
WITH cohort AS (SELECT signup_cohort_month,COUNT(DISTINCT user_id) AS cohort_size FROM dim_user GROUP BY signup_cohort_month),
months AS (SELECT DISTINCT SUBSTR(CAST(calendar_date AS VARCHAR(10)),1,7) AS report_month FROM dim_date),
activity AS (
 SELECT u.signup_cohort_month,SUBSTR(CAST(d.calendar_date AS VARCHAR(10)),1,7) AS report_month,COUNT(DISTINCT u.user_id) AS retained
 FROM fact_daily_user_engagement f JOIN dim_user u ON f.user_dim_key=u.user_dim_key
 JOIN dim_date d ON f.date_dim_key=d.date_dim_key WHERE f.is_active
 GROUP BY u.signup_cohort_month,SUBSTR(CAST(d.calendar_date AS VARCHAR(10)),1,7)
)
SELECT c.signup_cohort_month,m.report_month,c.cohort_size,COALESCE(a.retained,0) AS retained,
 ROUND(100.0*COALESCE(a.retained,0)/NULLIF(c.cohort_size,0),2) AS retention_pct
FROM cohort c CROSS JOIN months m LEFT JOIN activity a ON a.signup_cohort_month=c.signup_cohort_month AND a.report_month=m.report_month
WHERE m.report_month>=c.signup_cohort_month ORDER BY c.signup_cohort_month,m.report_month;

-- Q6: Monthly distinct users adopting each feature (not action counts)
SELECT d.year,d.month,COUNT(DISTINCT CASE WHEN j.did_like THEN u.user_id END) AS likers,
 COUNT(DISTINCT CASE WHEN j.did_share THEN u.user_id END) AS sharers,
 COUNT(DISTINCT CASE WHEN j.did_comment THEN u.user_id END) AS commenters,
 COUNT(DISTINCT CASE WHEN j.did_create THEN u.user_id END) AS creators
FROM fact_daily_user_engagement f JOIN dim_engagement_junk j ON f.engagement_junk_dim_key=j.engagement_junk_dim_key
JOIN dim_user u ON f.user_dim_key=u.user_dim_key JOIN dim_date d ON f.date_dim_key=d.date_dim_key
WHERE f.is_active GROUP BY d.year,d.month ORDER BY d.year,d.month;

-- Q7: Engagement by historical tier (active user-days, not distinct users)
SELECT u.user_tier,COUNT(*) AS eligible_user_days,SUM(CASE WHEN f.is_active THEN 1 ELSE 0 END) AS active_user_days,
 SUM(f.session_count) AS sessions,SUM(f.total_actions) AS actions
FROM fact_daily_user_engagement f JOIN dim_user u ON f.user_dim_key=u.user_dim_key GROUP BY u.user_tier ORDER BY u.user_tier;

-- Q8: Session-weighted average (approximate because daily averages are rounded)
SELECT ROUND(1.0*SUM(f.avg_session_duration_seconds*f.session_count)/NULLIF(SUM(f.session_count),0),2) AS weighted_avg_seconds
FROM fact_daily_user_engagement f WHERE f.session_count>0 AND f.avg_session_duration_seconds IS NOT NULL;

-- Q9: Daily activity by historical country; preserve inactive-day denominators
SELECT d.calendar_date,u.country,COUNT(*) AS eligible_users,SUM(CASE WHEN f.is_active THEN 1 ELSE 0 END) AS active_users
FROM fact_daily_user_engagement f JOIN dim_user u ON f.user_dim_key=u.user_dim_key JOIN dim_date d ON f.date_dim_key=d.date_dim_key
GROUP BY d.calendar_date,u.country ORDER BY d.calendar_date,u.country;

-- Q10: Current-tier perspective; reattribute past activity to today's tier
SELECT cur.user_tier,COUNT(DISTINCT hist.user_id) AS active_users,SUM(f.session_count) AS sessions
FROM fact_daily_user_engagement f JOIN dim_user hist ON f.user_dim_key=hist.user_dim_key
JOIN dim_user cur ON hist.user_id=cur.user_id AND cur.is_current
WHERE f.is_active GROUP BY cur.user_tier ORDER BY cur.user_tier;
