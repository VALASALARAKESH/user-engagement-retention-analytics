CREATE TABLE "fact_daily_user_engagement" (
	"date_dim_key" INTEGER NOT NULL,
	"user_dim_key" INTEGER NOT NULL,
	"engagement_junk_dim_key" INTEGER NOT NULL,
	"is_active" BOOLEAN NOT NULL,
	"session_count" INTEGER NOT NULL,
	"total_actions" INTEGER NOT NULL,
	"avg_session_duration_seconds" DECIMAL(10,2),
	"first_session_time" TIME,
	"last_session_time" TIME
);

CREATE TABLE "dim_date" (
	"date_dim_key" INTEGER NOT NULL UNIQUE,
	"calendar_date" DATE NOT NULL UNIQUE,
	"day_of_week" VARCHAR(10) NOT NULL,
	"day_of_month" INTEGER NOT NULL,
	"week_of_year" INTEGER NOT NULL,
	"month" INTEGER NOT NULL,
	"month_name" VARCHAR(10) NOT NULL,
	"quarter" INTEGER NOT NULL,
	"year" INTEGER NOT NULL,
	"is_weekend" BOOLEAN NOT NULL,
	PRIMARY KEY("date_dim_key")
);

CREATE TABLE "dim_user" (
	"user_dim_key" INTEGER NOT NULL UNIQUE,
	"user_id" INTEGER NOT NULL,
	"email" VARCHAR(255) NOT NULL,
	"signup_date" DATE NOT NULL,
	"signup_cohort_month" VARCHAR(7) NOT NULL,
	"user_tier" VARCHAR(20) NOT NULL,
	"country" VARCHAR(100) NOT NULL,
	"effective_date" DATE NOT NULL,
	"end_date" DATE,
	"is_current" BOOLEAN NOT NULL,
	PRIMARY KEY("user_dim_key")
);

CREATE TABLE "dim_engagement_junk" (
	"engagement_junk_dim_key" INTEGER NOT NULL UNIQUE,
	"did_like" BOOLEAN NOT NULL,
	"did_share" BOOLEAN NOT NULL,
	"did_comment" BOOLEAN NOT NULL,
	"did_create" BOOLEAN NOT NULL,
	"engagement_level" VARCHAR(20) NOT NULL,
	PRIMARY KEY("engagement_junk_dim_key")
);

ALTER TABLE "fact_daily_user_engagement"
ADD FOREIGN KEY("date_dim_key") REFERENCES "dim_date"("date_dim_key")
ON UPDATE NO ACTION ON DELETE CASCADE;

ALTER TABLE "fact_daily_user_engagement"
ADD FOREIGN KEY("user_dim_key") REFERENCES "dim_user"("user_dim_key")
ON UPDATE NO ACTION ON DELETE CASCADE;

ALTER TABLE "fact_daily_user_engagement"
ADD FOREIGN KEY("engagement_junk_dim_key") REFERENCES "dim_engagement_junk"("engagement_junk_dim_key")
ON UPDATE NO ACTION ON DELETE CASCADE;

-- Indexes on foreign key columns
CREATE INDEX "idx_fact_daily_user_engagement_date_dim_key" ON "fact_daily_user_engagement"("date_dim_key");
CREATE INDEX "idx_fact_daily_user_engagement_user_dim_key" ON "fact_daily_user_engagement"("user_dim_key");
CREATE INDEX "idx_fact_daily_user_engagement_engagement_junk_dim_key" ON "fact_daily_user_engagement"("engagement_junk_dim_key");

-- Relationships as drawn
-- fact_daily_user_engagement.date_dim_key -> dim_date.date_dim_key (many-to-one)
-- fact_daily_user_engagement.user_dim_key -> dim_user.user_dim_key (many-to-one)
-- fact_daily_user_engagement.engagement_junk_dim_key -> dim_engagement_junk.engagement_junk_dim_key (many-to-one)