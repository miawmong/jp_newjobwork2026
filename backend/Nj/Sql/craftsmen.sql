/* Dispatch Brain - craftsman statistics (READ-ONLY, SQL Server 2008 R2)
   Result sets:
     1 stats   - per EmpCode x JobType, last 180 days of new jobs (ChkReturn=1):
                 jobs, qty, active days, avg turnaround (fully billed jobs), non-OK ratio (RT+EP+DM),
                 open WIP (jobs of last 120 days not fully billed and not closed)
     2 profile - TEmpProfile flags / blocks for those craftsmen
     3 damage  - Job_EmpDamage deductions (rows, baht) per craftsman for jobs of last 180 days */
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @since180 datetime, @since120 datetime;
SET @since180 = DATEADD(day, -180, GETDATE());
SET @since120 = DATEADD(day, -120, GETDATE());

IF OBJECT_ID('tempdb..#jb') IS NOT NULL DROP TABLE #jb;
IF OBJECT_ID('tempdb..#b') IS NOT NULL DROP TABLE #b;

SELECT h.EmpCode, h.JobType, d.JobBarcode, h.JobDate, d.TtQty, ISNULL(d.JobClose, 0) AS JobClose
INTO #jb
FROM JobHead h JOIN JobDetail d ON d.DocNo = h.DocNo AND d.EmpCode = h.EmpCode
WHERE h.JobDate >= @since180 AND h.BillCancel = 0 AND h.ChkReturn = 1 AND d.TtQty > 0;

SELECT b.JobBarcode, MAX(b.BillDate) AS lb, SUM(b.OkTtl) AS ok, SUM(b.RtTtl + b.EpTtl + b.DmTtl) AS bad
INTO #b
FROM JobBill b
WHERE b.JobBarcode IN (SELECT JobBarcode FROM #jb)
GROUP BY b.JobBarcode;

-- 1 stats
SELECT jb.EmpCode, jb.JobType,
       COUNT(*) AS jobs,
       SUM(jb.TtQty) AS qty,
       COUNT(DISTINCT CONVERT(varchar(10), jb.JobDate, 120)) AS active_days,
       AVG(CASE WHEN ISNULL(b.ok, 0) + ISNULL(b.bad, 0) >= jb.TtQty THEN 1.0 * DATEDIFF(day, jb.JobDate, b.lb) END) AS tat,
       SUM(ISNULL(b.bad, 0)) / NULLIF(SUM(ISNULL(b.ok, 0) + ISNULL(b.bad, 0)), 0) AS nonok,
       SUM(CASE WHEN jb.JobDate >= @since120 AND jb.JobClose = 0
                 AND ISNULL(b.ok, 0) + ISNULL(b.bad, 0) < jb.TtQty THEN 1 ELSE 0 END) AS open_jobs,
       SUM(CASE WHEN jb.JobDate >= @since120 AND jb.JobClose = 0
                 AND ISNULL(b.ok, 0) + ISNULL(b.bad, 0) < jb.TtQty
                THEN jb.TtQty - ISNULL(b.ok, 0) - ISNULL(b.bad, 0) ELSE 0 END) AS open_qty,
       CONVERT(varchar(10), MAX(jb.JobDate), 120) AS last_job
FROM #jb jb LEFT JOIN #b b ON b.JobBarcode = jb.JobBarcode
GROUP BY jb.EmpCode, jb.JobType;

-- 2 profile
SELECT e.EmpCode, LTRIM(RTRIM(ISNULL(e.TitleName, '') + ISNULL(e.Name, ''))) AS name,
       ISNULL(e.Foundry, 0) f1, ISNULL(e.Dress, 0) f2, ISNULL(e.Polish, 0) f3, ISNULL(e.Bury, 0) f4,
       ISNULL(e.Bathe, 0) f5, ISNULL(e.Complete, 0) f6, ISNULL(e.Lee, 0) f7,
       ISNULL(e.status, 0) AS status, ISNULL(e.Lock_wg_Over, 0) AS lock_wg_over,
       ISNULL(e.Not_Open, 0) AS not_open
FROM TEmpProfile e
WHERE e.EmpCode IN (SELECT DISTINCT EmpCode FROM #jb);

-- 3 damage deductions
-- (Job_EmpDamage.JobBarcode is the repair job; its date comes from JobHead)
SELECT dm.Empcode AS EmpCode, COUNT(*) AS rows_, SUM(1.0 * dm.Qty * dm.Price) AS baht
FROM Job_EmpDamage dm
JOIN JobDetail d ON d.JobBarcode = dm.JobBarcode
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
WHERE h.JobDate >= @since180
GROUP BY dm.Empcode;

DROP TABLE #jb;
DROP TABLE #b;
