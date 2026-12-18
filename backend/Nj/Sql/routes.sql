/* Dispatch Brain - learned production routes (READ-ONLY, SQL Server 2008 R2)
   A "route event" = pieces of a lot leaving step CUR (JobGroup.JobNum) to step NXT:
     - JobStep jobstep=1 ("สั่งต่อ")               -> NXT = JobStep.Jobnum
     - JobBill_SendStock SendType='KP' (to Packing) -> NXT = 0 (route finished)
   MASK = steps (JobNum bits, 2^JobNum) the lot had already started before the event, excluding CUR.
   Backtest (2026-08-16..09-15, trained on the 11 months before): predicting NXT from (CUR, MASK)
   matched the dispatcher 78% of the time vs 45% for a fixed step order.
   Result sets:
     1 transitions - model ('live' = last 365 days, 'train' = 395..30 days ago, used by the shadow check,
                     'rlive' = last 365 days of pieces leaving a REPAIR job (ChkAccount/ChkAccountNot) - after a repair
                     the pieces redo later steps, a different route from new work),
                     cur, mask, nxt, n */
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @from datetime, @trainEnd datetime, @liveFrom datetime;
SET @from = DATEADD(day, -395, GETDATE());
SET @trainEnd = DATEADD(day, -30, GETDATE());
SET @liveFrom = DATEADD(day, -365, GETDATE());

IF OBJECT_ID('tempdb..#ev') IS NOT NULL DROP TABLE #ev;
IF OBJECT_ID('tempdb..#lj') IS NOT NULL DROP TABLE #lj;

SELECT s.mdate, s.Lotno AS LotNo, h.JobNum AS cur, s.Jobnum AS nxt, CASE WHEN h.ChkReturn = 1 THEN 0 ELSE 1 END AS rep
INTO #ev
FROM JobStep s
JOIN JobDetail d ON d.JobBarcode = s.Jobbarcode
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
WHERE s.jobstep = 1 AND s.mdate >= @from
  AND (h.ChkReturn = 1 OR h.ChkAccount = 1 OR h.ChkAccountNot = 1);

INSERT INTO #ev
SELECT ISNULL(ss.mdateSend, b.BillDate), b.Lotno, h.JobNum, 0, CASE WHEN h.ChkReturn = 1 THEN 0 ELSE 1 END
FROM JobBill_SendStock ss
JOIN JobBill b ON b.Billnumber = ss.billnumber
JOIN JobHead h ON h.DocNo = b.DocNo AND h.EmpCode = b.EmpCode
WHERE ss.SendType = 'KP' AND b.BillDate >= @from
  AND (h.ChkReturn = 1 OR h.ChkAccount = 1 OR h.ChkAccountNot = 1);

SELECT d.LotNo, h.JobNum, MIN(h.JobDate) AS fd
INTO #lj
FROM JobDetail d JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
WHERE d.LotNo IN (SELECT DISTINCT LotNo FROM #ev) AND h.ChkReturn = 1 AND h.BillCancel = 0
GROUP BY d.LotNo, h.JobNum;
CREATE INDEX ix_lj ON #lj (LotNo);

SELECT 'live' AS model, e.cur, e.mask, e.nxt, COUNT(*) AS n
FROM (SELECT ev.mdate, ev.cur, ev.nxt,
             ISNULL((SELECT SUM(POWER(2, lj.JobNum)) FROM #lj lj
                     WHERE lj.LotNo = ev.LotNo AND lj.fd <= ev.mdate AND lj.JobNum <> ev.cur), 0) AS mask
      FROM #ev ev WHERE ev.mdate >= @liveFrom AND ev.rep = 0) e
GROUP BY e.cur, e.mask, e.nxt
UNION ALL
SELECT 'rlive', e.cur, e.mask, e.nxt, COUNT(*)
FROM (SELECT ev.mdate, ev.cur, ev.nxt,
             ISNULL((SELECT SUM(POWER(2, lj.JobNum)) FROM #lj lj
                     WHERE lj.LotNo = ev.LotNo AND lj.fd <= ev.mdate AND lj.JobNum <> ev.cur), 0) AS mask
      FROM #ev ev WHERE ev.mdate >= @liveFrom AND ev.rep = 1) e
GROUP BY e.cur, e.mask, e.nxt
UNION ALL
SELECT 'train', e.cur, e.mask, e.nxt, COUNT(*)
FROM (SELECT ev.mdate, ev.cur, ev.nxt,
             ISNULL((SELECT SUM(POWER(2, lj.JobNum)) FROM #lj lj
                     WHERE lj.LotNo = ev.LotNo AND lj.fd <= ev.mdate AND lj.JobNum <> ev.cur), 0) AS mask
      FROM #ev ev WHERE ev.mdate < @trainEnd AND ev.rep = 0) e
GROUP BY e.cur, e.mask, e.nxt;

DROP TABLE #ev;
DROP TABLE #lj;
