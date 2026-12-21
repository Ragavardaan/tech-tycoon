-- Read-only. Run about 90 seconds after scheduling while competition is waiting.
select jobid,jobname,schedule,active,username
from cron.job where jobname='tech-tycoon-engine-30s';
select d.status,d.start_time,d.end_time,d.return_message
from cron.job_run_details d join cron.job j on j.jobid=d.jobid
where j.jobname='tech-tycoon-engine-30s' order by d.start_time desc limit 5;
select id,status,processed_tick,elapsed_at_anchor_seconds from public.tt_sessions where status='waiting';
