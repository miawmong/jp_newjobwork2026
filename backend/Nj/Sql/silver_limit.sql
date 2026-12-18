/* Dispatch Brain - craftsman silver-weight limit (READ-ONLY, SQL Server 2008 R2)
   Same logic as ..\craftsman_silver_limit_analysis.sql / craftsman_silver_limit_2026-09-17.xlsx sheet "วิธีคิด & สรุป";
   the ceilings are calculated in web/app.js (silverModel) so they can be tuned in ตั้งค่ากฎ.
     current limit   = deposit (A1Pay PayType 01, not the temporary-extension rows) x Rate_Cal  + active extension today
     held            = issued weight of open jobs not yet booked/paid - weight already billed back (no casting, 2025+)
     A capacity      = P75 weekly returned weight (active weeks of the last 12) x lead days / 7 x 1.2
     B risk          = deposit / silver price x trust (tenure, overdue silver recall, stale held work)
   Result sets:
     1 emp - one row per active craftsman with the raw figures */
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @End datetime, @Start datetime;
SET @End = CAST(CONVERT(varchar(10), GETDATE(), 120) AS datetime);
SET @Start = DATEADD(day, -83, @End);           -- 12 weeks

IF OBJECT_ID('tempdb..#emp') IS NOT NULL DROP TABLE #emp;
IF OBJECT_ID('tempdb..#bill') IS NOT NULL DROP TABLE #bill;
IF OBJECT_ID('tempdb..#wk') IS NOT NULL DROP TABLE #wk;
IF OBJECT_ID('tempdb..#held') IS NOT NULL DROP TABLE #held;

SELECT e.EmpCode, LTRIM(RTRIM(ISNULL(e.TitleName, '') + ISNULL(e.Name, ''))) AS name,
       ISNULL(e.Company, '') AS company, ISNULL(CAST(e.SilverUnlimit AS int), 0) AS unlimited,
       ISNULL(CAST(e.Lock_wg_Over AS int), 0) AS lock_wg_over, ISNULL(e.Rate_Cal, 0) AS rate_cal,
       ISNULL((SELECT SUM(p.TtPrice) FROM A1Pay p WHERE p.Empcode = e.EmpCode AND p.PayType = '01'
               AND ISNULL(p.Remark, '') NOT LIKE N'ขยายน้ำหนักเนื้อเงิน%'), 0) AS deposit,
       (SELECT MIN(h.JobDate) FROM JobHead h WHERE h.EmpCode = e.EmpCode AND h.BillCancel = 0 AND h.JobDate >= '20000101') AS first_job
INTO #emp
FROM TEmpProfile e
WHERE e.status = 1 AND e.EmpCode > 0;

-- weight returned in the last 12 weeks (OK + returned to shop + damaged)
SELECT b.EmpCode, h.JobType, DATEDIFF(day, @Start, b.BillDate) / 7 AS wk,
       ISNULL(b.OkWg, 0) + ISNULL(b.RtWg, 0) + ISNULL(b.DmWg, 0) AS wg,
       DATEDIFF(day, h.JobDate, b.BillDate) AS days
INTO #bill
FROM JobBill b
JOIN JobDetail d ON d.JobBarcode = b.JobBarcode
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
WHERE b.BillDate >= @Start AND b.BillDate < DATEADD(day, 1, @End)
  AND h.BillCancel = 0 AND ISNULL(h.C_OTHER1, 0) = 0
  AND b.EmpCode IN (SELECT EmpCode FROM #emp);

SELECT EmpCode, wk, SUM(wg) AS wg INTO #wk FROM #bill GROUP BY EmpCode, wk HAVING SUM(wg) > 0;

-- held now: open jobs (not casting, not closed, not yet in AccEmp2) issued weight minus weight billed back
SELECT d.EmpCode,
       SUM(CASE WHEN r.remain > 0 THEN r.remain ELSE 0 END) AS held,
       SUM(CASE WHEN r.remain > 0 AND DATEDIFF(day, h.JobDate, @End) > 30 THEN r.remain ELSE 0 END) AS held_over30
INTO #held
FROM JobDetail d
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
CROSS APPLY (SELECT d.Ttlwg - ISNULL((SELECT SUM(ISNULL(OkWg,0) + ISNULL(RtWg,0) + ISNULL(DmWg,0))
                                      FROM JobBill b WHERE b.JobBarcode = d.JobBarcode), 0) AS remain) r
WHERE h.BillCancel = 0 AND ISNULL(h.C_OTHER1, 0) = 0 AND d.JobClose = 0 AND ISNULL(d.ListNo, '') <> '' AND d.JobNum <> 1
  AND NOT EXISTS (SELECT 1 FROM AccEmp2 a WHERE a.JobBarcode = d.JobBarcode)
  AND h.JobDate >= '20250101' AND d.EmpCode IN (SELECT EmpCode FROM #emp)
GROUP BY d.EmpCode;

-- 1 emp
-- speed 2026-12-01 (this step was 9 s): overdue silver recalls are found once for everybody instead of per craftsman
-- (the per-row look-up joined SVTran on "Ref_No = doc OR SVPDocNo = doc", which cannot use an index)
IF OBJECT_ID('tempdb..#svp') IS NOT NULL DROP TABLE #svp;
SELECT s.EmpCode, s.Doc_No, s.SVQty
INTO #svp
FROM SVPHRec s
WHERE s.SVPDocType = 3 AND s.Date >= '20260101' AND s.Date < DATEADD(day, -30, @End) AND s.SVQty > 0;
IF OBJECT_ID('tempdb..#svp_done') IS NOT NULL DROP TABLE #svp_done;
SELECT a.Ref_No AS Doc_No INTO #svp_done FROM SVTran a JOIN SVTran2 b ON a.Date = b.Date AND a.Doc_No = b.Doc_No
      WHERE a.Doc_Type = 'RET' AND a.Ref_No IN (SELECT Doc_No FROM #svp)
UNION SELECT b.SVPDocNo FROM SVTran a JOIN SVTran2 b ON a.Date = b.Date AND a.Doc_No = b.Doc_No
      WHERE a.Doc_Type = 'RET' AND b.SVPDocNo IN (SELECT Doc_No FROM #svp)
UNION SELECT v.SVP_DocNo FROM Acc_VCN_Detail v JOIN AcVoucherDetail vd ON vd.Doc_No = v.VCN_DocNo
      WHERE v.SVP_DocNo IN (SELECT Doc_No FROM #svp) AND v.IsActive = 1 AND vd.Description LIKE N'%แทนเนื้อเงิน%';

SELECT e.EmpCode, e.name, e.company, e.unlimited, e.lock_wg_over, e.rate_cal, e.deposit,
       DATEDIFF(day, e.first_job, @End) AS tenure_days,
       ISNULL(hd.held, 0) AS held, ISNULL(hd.held_over30, 0) AS held_over30,
       -- P75 of the active weeks
       (SELECT MIN(x.wg) FROM (SELECT w.wg, ROW_NUMBER() OVER (ORDER BY w.wg) AS r, COUNT(*) OVER () AS c
                               FROM #wk w WHERE w.EmpCode = e.EmpCode) x
        WHERE x.r >= CEILING(x.c * 0.75)) AS p75_week,
       (SELECT COUNT(*) FROM #wk w WHERE w.EmpCode = e.EmpCode) AS active_weeks,
       (SELECT MIN(x.days) FROM (SELECT b.days, ROW_NUMBER() OVER (ORDER BY b.days) AS r, COUNT(*) OVER () AS c
                                 FROM #bill b WHERE b.EmpCode = e.EmpCode AND b.wg > 0) x
        WHERE x.r >= CEILING(x.c * 0.5)) AS med_days,
       (SELECT TOP 1 b.JobType FROM #bill b WHERE b.EmpCode = e.EmpCode GROUP BY b.JobType ORDER BY SUM(b.wg) DESC) AS main_type,
       -- silver recall (SVP type 3, 2026+) older than 30 days, not received back and not deducted in money
       ISNULL((SELECT SUM(s.SVQty) FROM #svp s
               WHERE s.EmpCode = e.EmpCode AND NOT EXISTS (SELECT 1 FROM #svp_done x WHERE x.Doc_No = s.Doc_No)), 0) AS svp_overdue_wg,
       -- temporary extension in force today (A1SilverExtend, not cancelled)
       ISNULL((SELECT SUM(x.ExtendWg) FROM A1SilverExtend x
               WHERE x.Empcode = e.EmpCode AND x.Status IN (0, 1)
                 AND @End >= CAST(CONVERT(varchar(10), x.StartDate, 120) AS datetime)
                 AND @End <= CAST(CONVERT(varchar(10), CASE WHEN x.Status = 1 AND x.CloseDate < x.ExpireDate THEN x.CloseDate ELSE x.EndDate END, 120) AS datetime)), 0) AS ext_now,
       (SELECT COUNT(*) FROM A1SilverExtend x WHERE x.Empcode = e.EmpCode AND x.Status IN (0, 1)) AS ext_approvals
FROM #emp e
LEFT JOIN #held hd ON hd.EmpCode = e.EmpCode;

DROP TABLE #emp;
DROP TABLE #bill;
DROP TABLE #wk;
DROP TABLE #held;
