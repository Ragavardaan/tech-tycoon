-- Run separately after migration and tests. First enable Supabase Cron in dashboard.
-- One permanent name: rerunning updates this same job, not a second job.
select cron.schedule('tech-tycoon-engine-30s','30 seconds','select tt_private.engine_cron();') as job_id;
