/* Dispatch Brain - work each craftsman holds (READ-ONLY, SQL Server 2008 R2)       user 2026-11-11 (tab บ้านช่าง)
   Result set:
     1 jobs - every open job ticket of the last 120 days (same window as Control Tower):
              pieces still at the craftsman = ticket qty - MAX(pieces billed back, pieces returned and waiting for QC);
              a ticket counts as open until 90% of its pieces are back (Control Tower's Held rule).
              pass_ok = 0 -> bill opened but not checked out yet (ตรวจออก): the work is about to go to the craftsman.
     2 perf - per craftsman, last 90 days (user 2026-11-11, quick performance overview):
              finish of a ticket = day >= 90% of its pieces were handed back (JobKeep = handed back for QC, else JobBill);
              done_due / done_ontime = tickets past their due date that were finished / finished by JobHead.DueDate;
              open_overdue = tickets past due and still not 90% back; tat = avg days ticket -> finish;
              nonok = (RT+EP+DM) / pieces billed; back30 / back60 = pieces billed in the last 30 days / the 60 days before.
     3 empstep - pieces billed per craftsman x step, last 30 days (daily output of each step, tab ภาพรวมงาน).
   The page keeps only lots Control Tower still tracks and ranks them with Control Tower's order risk. */
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @since datetime;
SET @since = DATEADD(day, -120, CAST(CONVERT(varchar(10), GETDATE(), 120) AS datetime));

IF OBJECT_ID('tempdb..#h') IS NOT NULL DROP TABLE #h;

SELECT d.JobBarcode, d.DocNo, h.EmpCode, h.JobType, h.JobNum, RTRIM(h.JobName) AS job_name,
       CASE WHEN h.ChkAccount = 1 THEN 'charged' WHEN h.ChkAccountNot = 1 THEN 'free' ELSE 'new' END AS kind,
       h.JobDate, h.DueDate, d.TtQty AS qty, d.Ttlwg AS wg,
       ISNULL(b.back, 0) AS billed, ISNULL(k.kept, 0) AS kept,
       b.last_back, k.last_kept, ISNULL(k.rounds, 0) AS rounds,   -- user 2026-11-13: return status per ticket
       CAST(ISNULL(d.pass_ok, 0) AS int) AS pass_ok, d.pass_date,
       d.OrderNo, RTRIM(d.CustCode) AS CustCode, d.LotNo, d.Article, d.Barcode
INTO #h
FROM JobDetail d
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
LEFT JOIN (SELECT JobBarcode, SUM(ISNULL(OkTtl, 0) + ISNULL(RtTtl, 0) + ISNULL(EpTtl, 0) + ISNULL(DmTtl, 0)) AS back, MIN(BillDate) AS first_back, MAX(BillDate) AS last_back
           FROM JobBill WHERE BillDate >= @since GROUP BY JobBarcode) b ON b.JobBarcode = d.JobBarcode
LEFT JOIN (SELECT JobBarcode, SUM(ISNULL(TtQty, 0)) AS kept, MIN(mdate) AS first_kept, MAX(mdate) AS last_kept, COUNT(*) AS rounds
           FROM JobKeep WHERE mdate >= @since GROUP BY JobBarcode) k ON k.JobBarcode = d.JobBarcode
WHERE h.JobDate >= @since AND h.BillCancel = 0 AND ISNULL(d.JobClose, 0) = 0 AND d.TtQty > 0
  AND h.JobType BETWEEN 1 AND 7
  AND (CASE WHEN ISNULL(b.back, 0) > ISNULL(k.kept, 0) THEN ISNULL(b.back, 0) ELSE ISNULL(k.kept, 0) END) < 0.9 * d.TtQty
  -- Control Tower's Held rule (user 2026-11-11, same filtering as CT / Dispatch Brain): a partly returned ticket is no
  -- longer held once the lot has gone on to another step after the first return
  AND NOT ((b.first_back IS NOT NULL OR k.first_kept IS NOT NULL)
           AND EXISTS (SELECT 1 FROM JobDetail d2 JOIN JobHead h2 ON h2.DocNo = d2.DocNo AND h2.EmpCode = d2.EmpCode
                       WHERE d2.LotNo = d.LotNo AND h2.BillCancel = 0 AND h2.JobType <> h.JobType AND d2.JobBarcode <> d.JobBarcode
                         AND h2.JobDate >= CAST(CONVERT(varchar(10),
                               CASE WHEN b.first_back IS NULL OR (k.first_kept IS NOT NULL AND k.first_kept < b.first_back) THEN k.first_kept ELSE b.first_back END,
                               120) AS datetime)));

-- 1 jobs
SELECT h.JobBarcode, h.DocNo AS doc_no, h.EmpCode, h.JobType, h.JobNum, h.job_name, h.kind,
       CONVERT(varchar(16), h.JobDate, 120) AS job_dt, CONVERT(varchar(10), h.DueDate, 120) AS job_due,
       h.qty, h.wg, h.billed, h.kept, h.rounds,
       CONVERT(varchar(10), CASE WHEN h.last_back IS NULL OR h.last_kept > h.last_back THEN h.last_kept ELSE h.last_back END, 120) AS last_ret,
       h.qty - (CASE WHEN h.billed > h.kept THEN h.billed ELSE h.kept END) AS held,
       h.pass_ok, CONVERT(varchar(16), h.pass_date, 120) AS pass_dt,
       h.OrderNo, h.CustCode, h.LotNo, h.Article,
       (SELECT MAX(l.ListNo) FROM OrdLotno l WHERE l.LotNo = h.LotNo) AS list_no,
       LTRIM(RTRIM(ISNULL(e.TitleName, '') + ISNULL(e.Name, ''))) AS emp_name,
       COALESCE(NULLIF(LTRIM(RTRIM((SELECT MAX(c.picture) FROM CPriceSale c WHERE c.Barcode = h.Barcode AND h.Barcode <> ''))), ''),
                NULLIF(LTRIM(RTRIM((SELECT MAX(p.Picture_scale) FROM CProfile p WHERE p.Article = h.Article))), '')) AS picture
FROM #h h
LEFT JOIN TEmpProfile e ON e.EmpCode = h.EmpCode;

DROP TABLE #h;

/* ---- 2 perf: performance of each craftsman, last 90 days ---- */
DECLARE @t0 datetime, @s90 datetime, @s30 datetime;
SET @t0 = CAST(CONVERT(varchar(10), GETDATE(), 120) AS datetime);
SET @s90 = DATEADD(day, -90, @t0);
SET @s30 = DATEADD(day, -30, @t0);


IF OBJECT_ID('tempdb..#pj') IS NOT NULL DROP TABLE #pj;
SELECT h.EmpCode, d.JobBarcode, d.LotNo, h.JobType, h.JobDate, h.DueDate, d.TtQty AS qty,
       ISNULL(b.back, 0) AS billed, ISNULL(b.bad, 0) AS bad, b.last_bill,
       ISNULL(k.kept, 0) AS kept, k.last_keep
INTO #pj
FROM JobDetail d
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
LEFT JOIN (SELECT JobBarcode, SUM(ISNULL(OkTtl, 0) + ISNULL(RtTtl, 0) + ISNULL(EpTtl, 0) + ISNULL(DmTtl, 0)) AS back,
                  SUM(ISNULL(RtTtl, 0) + ISNULL(EpTtl, 0) + ISNULL(DmTtl, 0)) AS bad, MAX(BillDate) AS last_bill
           FROM JobBill WHERE BillDate >= @s90 GROUP BY JobBarcode) b ON b.JobBarcode = d.JobBarcode
LEFT JOIN (SELECT JobBarcode, SUM(ISNULL(TtQty, 0)) AS kept, MAX(mdate) AS last_keep
           FROM JobKeep WHERE mdate >= @s90 GROUP BY JobBarcode) k ON k.JobBarcode = d.JobBarcode
WHERE h.JobDate >= @s90 AND h.BillCancel = 0 AND d.TtQty > 0 AND h.JobType BETWEEN 1 AND 7;

-- finish = the day the craftsman handed back >= 90% (pieces kept for QC count, they were handed back that day)
IF OBJECT_ID('tempdb..#pf') IS NOT NULL DROP TABLE #pf;
SELECT p.*,
       CASE WHEN p.kept >= 0.9 * p.qty AND (p.last_bill IS NULL OR p.last_keep <= p.last_bill OR p.billed < 0.9 * p.qty) THEN p.last_keep
            WHEN p.billed >= 0.9 * p.qty THEN p.last_bill END AS fin
INTO #pf FROM #pj p;

IF OBJECT_ID('tempdb..#pe') IS NOT NULL DROP TABLE #pe;
SELECT EmpCode,
       SUM(CASE WHEN fin IS NOT NULL AND DueDate < @t0 THEN 1 ELSE 0 END) AS done_due,
       SUM(CASE WHEN fin IS NOT NULL AND DueDate < @t0 AND CAST(CONVERT(varchar(10), fin, 120) AS datetime) <= DueDate THEN 1 ELSE 0 END) AS done_ontime,
       SUM(CASE WHEN fin IS NULL AND DueDate < @t0 THEN 1 ELSE 0 END) AS open_overdue,
       AVG(CASE WHEN fin IS NOT NULL THEN 1.0 * DATEDIFF(day, JobDate, fin) END) AS tat,
       AVG(CASE WHEN fin IS NOT NULL AND fin > DueDate + 1 THEN 1.0 * DATEDIFF(day, DueDate, fin) END) AS late_days,
       SUM(bad) * 1.0 / NULLIF(SUM(billed), 0) AS nonok,
       SUM(qty) AS qty90
INTO #pe FROM #pf GROUP BY EmpCode;

-- pieces handed back per period (bills by bill date)
IF OBJECT_ID('tempdb..#pb') IS NOT NULL DROP TABLE #pb;
SELECT h.EmpCode,
       SUM(CASE WHEN b.BillDate >= @s30 THEN ISNULL(b.OkTtl, 0) + ISNULL(b.RtTtl, 0) + ISNULL(b.EpTtl, 0) + ISNULL(b.DmTtl, 0) ELSE 0 END) AS back30,
       SUM(CASE WHEN b.BillDate < @s30 THEN ISNULL(b.OkTtl, 0) + ISNULL(b.RtTtl, 0) + ISNULL(b.EpTtl, 0) + ISNULL(b.DmTtl, 0) ELSE 0 END) AS back60,
       COUNT(DISTINCT CASE WHEN b.BillDate >= @s30 THEN CONVERT(varchar(10), b.BillDate, 120) END) AS days30
INTO #pb
FROM JobBill b
JOIN JobDetail d ON d.JobBarcode = b.JobBarcode
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
WHERE b.BillDate >= @s90 AND h.BillCancel = 0 AND h.JobType BETWEEN 1 AND 7
GROUP BY h.EmpCode;

-- 2 perf
SELECT COALESCE(e.EmpCode, b.EmpCode) AS EmpCode, ISNULL(e.done_due, 0) AS done_due, ISNULL(e.done_ontime, 0) AS done_ontime,
       ISNULL(e.open_overdue, 0) AS open_overdue, e.tat, e.late_days, e.nonok, ISNULL(e.qty90, 0) AS qty90,
       ISNULL(b.back30, 0) AS back30, ISNULL(b.back60, 0) AS back60, ISNULL(b.days30, 0) AS days30
FROM #pe e FULL OUTER JOIN #pb b ON b.EmpCode = e.EmpCode;
DROP TABLE #pj; DROP TABLE #pf; DROP TABLE #pe; DROP TABLE #pb;

-- 3 empstep
SELECT h.EmpCode, h.JobType, SUM(ISNULL(b.OkTtl, 0) + ISNULL(b.RtTtl, 0) + ISNULL(b.EpTtl, 0) + ISNULL(b.DmTtl, 0)) AS back30
FROM JobBill b
JOIN JobDetail d ON d.JobBarcode = b.JobBarcode
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
WHERE b.BillDate >= @s30 AND h.BillCancel = 0 AND h.JobType BETWEEN 1 AND 7
GROUP BY h.EmpCode, h.JobType;
