// Schedules SalesKpiBatch nightly at 02:00 (org time). Run once; abort it from Setup > Scheduled Jobs.
System.schedule('Sales KPI nightly', '0 0 2 * * ?', new SalesKpiBatch());
