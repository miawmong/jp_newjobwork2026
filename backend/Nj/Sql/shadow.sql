/* Dispatch Brain - shadow check: compare the rules with what people actually did (READ-ONLY)
   Result sets:
     1 steps  - routing decisions of last 30 days: next-step orders (JobStep jobstep=1) and sends to Packing
                (JobBill_SendStock KP, act_jobnum = 0), with the lot's progress mask at that time
                (mask = 2^JobNum of steps already started, excluding the current step) -> tested against the
                'train' route model, which only uses data older than 30 days
     2 picks  - new jobs dispatched in last 14 days (who was actually chosen) */
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @since datetime;
SET @since = DATEADD(day, -30, GETDATE());

IF OBJECT_ID('tempdb..#s') IS NOT NULL DROP TABLE #s;
IF OBJECT_ID('tempdb..#lj') IS NOT NULL DROP TABLE #lj;

SELECT s.Num, s.Lotno, s.mdate, h.JobType AS cur_type, h.JobNum AS cur_jobnum,
       g.Jobtype AS act_type, s.Jobnum AS act_jobnum, s.Qty, s.UserName
INTO #s
FROM JobStep s
JOIN JobDetail d ON d.JobBarcode = s.Jobbarcode
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
JOIN JobGroup g ON g.JobNum = s.Jobnum
WHERE s.jobstep = 1 AND s.mdate >= @since AND h.ChkReturn = 1;

-- pieces sent to Packing are also a routing decision (next = 0), otherwise the check would only see forward moves
INSERT INTO #s
SELECT ss.Numsend, b.Lotno, ISNULL(ss.mdateSend, b.BillDate), h.JobType, h.JobNum, 0, 0, ss.ttqty, ss.Userid
FROM JobBill_SendStock ss
JOIN JobBill b ON b.Billnumber = ss.billnumber
JOIN JobHead h ON h.DocNo = b.DocNo AND h.EmpCode = b.EmpCode
WHERE ss.SendType = 'KP' AND h.ChkReturn = 1 AND ISNULL(ss.mdateSend, b.BillDate) >= @since;

SELECT d.LotNo, h.JobNum, MIN(h.JobDate) AS fd
INTO #lj
FROM JobDetail d JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
WHERE d.LotNo IN (SELECT Lotno FROM #s) AND h.ChkReturn = 1 AND h.BillCancel = 0
GROUP BY d.LotNo, h.JobNum;
CREATE INDEX ix_lj ON #lj (LotNo);

-- 1 steps
SELECT s.Num, s.Lotno, CONVERT(varchar(10), s.mdate, 120) AS dt, s.cur_type, s.cur_jobnum, s.act_type, s.act_jobnum, s.Qty, s.UserName,
       ISNULL((SELECT SUM(POWER(2, lj.JobNum)) FROM #lj lj
               WHERE lj.LotNo = s.Lotno AND lj.fd <= s.mdate AND lj.JobNum <> s.cur_jobnum), 0) AS mask
FROM #s s;

-- 2 picks
SELECT h.JobType, d.Article, h.EmpCode, CONVERT(varchar(10), h.JobDate, 120) AS dt, d.TtQty, h.UserName
FROM JobHead h JOIN JobDetail d ON d.DocNo = h.DocNo AND d.EmpCode = h.EmpCode
WHERE h.JobDate >= DATEADD(day, -14, GETDATE()) AND h.BillCancel = 0 AND h.ChkReturn = 1 AND d.TtQty > 0;

DROP TABLE #s;
DROP TABLE #lj;
