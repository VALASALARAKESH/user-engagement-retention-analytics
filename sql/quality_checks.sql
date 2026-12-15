-- Each check returns a violation count; all must equal zero.
SELECT 'duplicate_user_day' AS check_name, COUNT(*) AS violations FROM (
 SELECT f.date_dim_key,u.user_id FROM fact_daily_user_engagement f JOIN dim_user u ON f.user_dim_key=u.user_dim_key
 GROUP BY f.date_dim_key,u.user_id HAVING COUNT(*)>1
) x
UNION ALL SELECT 'missing_eligible_snapshot',COUNT(*) FROM dim_date d JOIN dim_user u
 ON d.calendar_date>=u.signup_date AND d.calendar_date>=u.effective_date AND (u.end_date IS NULL OR d.calendar_date<u.end_date)
 LEFT JOIN fact_daily_user_engagement f ON f.date_dim_key=d.date_dim_key AND f.user_dim_key=u.user_dim_key WHERE f.user_dim_key IS NULL
UNION ALL SELECT 'wrong_scd_version',COUNT(*) FROM fact_daily_user_engagement f JOIN dim_date d ON f.date_dim_key=d.date_dim_key JOIN dim_user u ON f.user_dim_key=u.user_dim_key
 WHERE d.calendar_date<u.signup_date OR d.calendar_date<u.effective_date OR (u.end_date IS NOT NULL AND d.calendar_date>=u.end_date)
UNION ALL SELECT 'scd_overlap',COUNT(*) FROM dim_user a JOIN dim_user b ON a.user_id=b.user_id AND a.user_dim_key<b.user_dim_key
 WHERE (a.end_date IS NULL OR b.effective_date<a.end_date) AND (b.end_date IS NULL OR a.effective_date<b.end_date)
UNION ALL SELECT 'current_version_count',COUNT(*) FROM (SELECT user_id FROM dim_user GROUP BY user_id HAVING SUM(CASE WHEN is_current THEN 1 ELSE 0 END)<>1) x
UNION ALL SELECT 'invalid_scd_period',COUNT(*) FROM dim_user WHERE (end_date IS NOT NULL AND end_date<=effective_date) OR (is_current AND end_date IS NOT NULL) OR (NOT is_current AND end_date IS NULL)
UNION ALL SELECT 'negative_counts',COUNT(*) FROM fact_daily_user_engagement WHERE session_count<0 OR total_actions<0 OR avg_session_duration_seconds<0
UNION ALL SELECT 'inactive_has_activity',COUNT(*) FROM fact_daily_user_engagement f JOIN dim_engagement_junk j ON f.engagement_junk_dim_key=j.engagement_junk_dim_key
 WHERE NOT f.is_active AND (f.session_count<>0 OR f.total_actions<>0 OR j.did_like OR j.did_share OR j.did_comment OR j.did_create OR f.avg_session_duration_seconds IS NOT NULL OR f.first_session_time IS NOT NULL OR f.last_session_time IS NOT NULL)
UNION ALL SELECT 'active_missing_session',COUNT(*) FROM fact_daily_user_engagement WHERE is_active AND (session_count<=0 OR avg_session_duration_seconds IS NULL OR first_session_time IS NULL OR last_session_time IS NULL OR last_session_time<first_session_time)
UNION ALL SELECT 'duplicate_junk_combo',COUNT(*) FROM (SELECT did_like,did_share,did_comment,did_create FROM dim_engagement_junk GROUP BY did_like,did_share,did_comment,did_create HAVING COUNT(*)>1) x
UNION ALL SELECT 'junk_combo_count',CASE WHEN COUNT(*)=16 THEN 0 ELSE 1 END FROM dim_engagement_junk
UNION ALL SELECT 'cohort_mismatch',COUNT(*) FROM dim_user WHERE signup_cohort_month<>SUBSTR(CAST(signup_date AS VARCHAR(10)),1,7)
UNION ALL SELECT 'unstable_signup',COUNT(*) FROM (SELECT user_id FROM dim_user GROUP BY user_id HAVING COUNT(DISTINCT signup_date)>1 OR COUNT(DISTINCT signup_cohort_month)>1) x;
