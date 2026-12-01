package com.gathin.tvhome;

import android.app.job.JobInfo;
import android.app.job.JobParameters;
import android.app.job.JobScheduler;
import android.app.job.JobService;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.util.Log;

public class RedirectJobService extends JobService {

    private static final String TAG = "HomeRedirect";
    private static final int JOB_ID = 4310;
    private static final int STARTUP_JOB_ID = 4311;

    static void schedule(Context ctx) {
        JobScheduler js = (JobScheduler)
                ctx.getSystemService(Context.JOB_SCHEDULER_SERVICE);

        if (js == null) return;

        ComponentName component =
                new ComponentName(ctx, RedirectJobService.class);

        if (js.getPendingJob(JOB_ID) == null) {
            JobInfo periodic = new JobInfo.Builder(JOB_ID, component)
                    .setPersisted(true)
                    .setPeriodic(15 * 60_000L)
                    .build();

            js.schedule(periodic);
        }

        if (js.getPendingJob(STARTUP_JOB_ID) == null) {
            JobInfo startup = new JobInfo.Builder(
                    STARTUP_JOB_ID, component)
                    .setPersisted(true)
                    .setMinimumLatency(10_000L)
                    .setOverrideDeadline(30_000L)
                    .build();

            js.schedule(startup);
        }
    }

    @Override
    public boolean onStartJob(JobParameters params) {
        Log.i(TAG, "Redirect job fired: " + params.getJobId());

        if (HomeRedirectService.isEnabled(this)) {
            startService(new Intent(
                    this, HomeRedirectService.class));
        }

        return false;
    }

    @Override
    public boolean onStopJob(JobParameters params) {
        return true;
    }
}
