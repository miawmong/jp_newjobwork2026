/* Dispatch Brain - QC inspector KPI ranking (READ-ONLY, SQL Server 2008 R2) - user 2026-11-18
   Last 180 days of QC bills (JobBillQc) by Department Q codes. The page (web/app.js buildQcKpi) turns these into a ranked
   score: volume weighted by step difficulty, find index, urgent-work check (from qc.sql set 7 rush), escapes, waiting time.
   Result sets:
     1 base  - per QC code: bills, active days, bills in the last 30 days, earned standard minutes (each bill counted at the
               factory average minutes for its step x lot size), measured actual minutes vs standard minutes (speed),
               bills with a receipt (JobKeep) and how many were billed within 1 day of the receipt
     2 find  - per QC code x JobType: bills, bills where QC found RT/EP/DM, bills passed (OkQty > 0) at least 30 days ago
     3 esc   - per QC code x JobType: passed bills later "escaped" - a later step's QC remark of a defect that belongs to this
               step (keywords as web/defect_categories.json repairGroups) on the same lot within 45 days, while this bill
               had no remark of that kind
     4 workdays    - factory QC working days (>= 50 bills by Department Q that day)
     5 persondays  - per QC code x day: bills (attendance = own days on factory working days / factory days in own span)
     6 std         - standard minutes per bill by step x lot size (bk); JobType 0 = all bills (fallback). Used by the
                     OT worklist (user 2026-11-20: which bills each person should finish in the OT hour)
   Standard minutes = mean gap between two consecutive bills of the same QC person on the same day (gaps over 45 min are
   breaks and are dropped), per step x lot size (1-5 / 6-20 / 21-100 / 101-500 / >500 pcs). */
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @today datetime, @a datetime, @o datetime;
SET @today = CAST(CONVERT(varchar(10), GETDATE(), 120) AS datetime);
SET @a = DATEADD(day, -180, @today);
SET @o = DATEADD(day, -30, @today);

IF OBJECT_ID('tempdb..#b') IS NOT NULL DROP TABLE #b;
IF OBJECT_ID('tempdb..#g') IS NOT NULL DROP TABLE #g;
IF OBJECT_ID('tempdb..#std') IS NOT NULL DROP TABLE #std;
IF OBJECT_ID('tempdb..#rm') IS NOT NULL DROP TABLE #rm;
IF OBJECT_ID('tempdb..#cm') IS NOT NULL DROP TABLE #cm;

SELECT qc.billnumber, qc.idQC, h.JobType, b.Lotno, qc.mdate, CONVERT(varchar(10), qc.mdate, 120) AS d,
       ISNULL(qc.Qty, 0) AS qty, ISNULL(qc.OkQty, 0) AS ok,
       CASE WHEN ISNULL(qc.RtQty, 0) + ISNULL(qc.EpQty, 0) + ISNULL(qc.DmQty, 0) > 0 THEN 1 ELSE 0 END AS bad,
       CASE WHEN ISNULL(qc.Qty, 0) <= 5 THEN 1 WHEN qc.Qty <= 20 THEN 2 WHEN qc.Qty <= 100 THEN 3 WHEN qc.Qty <= 500 THEN 4 ELSE 5 END AS bk,
       (SELECT MAX(k.mdate) FROM JobKeep k WHERE k.JobBarcode = qc.Jobbarcode AND k.mdate <= qc.mdate) AS kdate,
       qc.Jobbarcode, qc.Num,
       ROW_NUMBER() OVER (PARTITION BY qc.idQC ORDER BY qc.mdate, qc.billnumber) AS rn
INTO #b
FROM JobBillQc qc
JOIN JobBillQcName n ON n.idQC = qc.idQC AND n.Department = 'Q'
JOIN JobBill b ON b.Billnumber = qc.billnumber
JOIN JobHead h ON h.DocNo = b.DocNo AND h.EmpCode = b.EmpCode
WHERE qc.mdate >= @a AND qc.mdate < @today;
CREATE INDEX ix_b ON #b(idQC, rn);

-- gap to the previous bill of the same person on the same day (minutes), dropped when > 45 (break)
SELECT b1.idQC, b1.JobType, b1.bk, DATEDIFF(second, b0.mdate, b1.mdate) / 60.0 AS gap
INTO #g
FROM #b b1 JOIN #b b0 ON b0.idQC = b1.idQC AND b0.rn = b1.rn - 1 AND b0.d = b1.d
WHERE DATEDIFF(second, b0.mdate, b1.mdate) <= 45 * 60;

SELECT JobType, bk, AVG(gap) AS std_min, COUNT(*) AS n INTO #std FROM #g GROUP BY JobType, bk;
DECLARE @all float; SELECT @all = AVG(gap) FROM #g;

-- 1 base
SELECT b.idQC, LTRIM(RTRIM(n.name)) AS name, COUNT(*) AS bills, COUNT(DISTINCT b.d) AS days,
       SUM(CASE WHEN b.mdate >= @o THEN 1 ELSE 0 END) AS bills30,
       SUM(ISNULL(CASE WHEN s.n >= 30 THEN s.std_min END, @all)) AS earned_min,
       (SELECT SUM(g.gap) FROM #g g WHERE g.idQC = b.idQC) AS act_min,
       (SELECT SUM(ISNULL(CASE WHEN s2.n >= 30 THEN s2.std_min END, @all)) FROM #g g LEFT JOIN #std s2 ON s2.JobType = g.JobType AND s2.bk = g.bk
         WHERE g.idQC = b.idQC) AS act_std_min,
       SUM(CASE WHEN b.kdate IS NOT NULL THEN 1 ELSE 0 END) AS nk,
       SUM(CASE WHEN b.kdate IS NOT NULL AND DATEDIFF(day, b.kdate, b.mdate) <= 1 THEN 1 ELSE 0 END) AS in1d,
       MIN(b.d) AS first_d, MAX(b.d) AS last_d
FROM #b b
JOIN JobBillQcName n ON n.idQC = b.idQC
LEFT JOIN #std s ON s.JobType = b.JobType AND s.bk = b.bk
GROUP BY b.idQC, n.name;

-- 2 find
SELECT idQC, JobType, COUNT(*) AS bills, SUM(bad) AS flagged,
       SUM(CASE WHEN ok > 0 AND mdate < @o THEN 1 ELSE 0 END) AS passed
FROM #b GROUP BY idQC, JobType;

-- 3 esc: remarks categorised as in web/defect_categories.json (first match wins, same order)
CREATE INDEX ix_lot ON #b(Lotno, JobType, mdate);
SELECT q.billnumber, q.Lotno, q.JobType, q.mdate,
  CASE WHEN r.txt LIKE N'%925%' OR r.txt LIKE N'%ตรา%' OR r.txt LIKE N'%ตอก%' THEN 'mark'
       WHEN r.txt LIKE N'%หยอดสี%' OR r.txt LIKE N'%ลงสี%' THEN 'enamel'
       WHEN r.txt LIKE N'%ชุบ%' OR r.txt LIKE N'%สีอ่อน%' OR r.txt LIKE N'%สีจืด%' OR r.txt LIKE N'%สีทอง%' OR r.txt LIKE N'%สีเข้ม%' OR r.txt LIKE N'%เหลือง%' OR r.txt LIKE N'%กันหมอง%' OR r.txt LIKE N'%โรเดียม%' THEN 'plating'
       WHEN r.txt LIKE N'%พ.%' OR r.txt LIKE N'%พลอย%' OR r.txt LIKE N'%หิน%' OR r.txt LIKE N'%มุก%' OR r.txt LIKE N'%กระเปาะ%' OR r.txt LIKE N'%กระเปราะ%' OR r.txt LIKE N'%เตย%' OR r.txt LIKE N'%เม็ดแตก%' OR r.txt LIKE N'%ช่องไฟ%' THEN 'stone'
       WHEN r.txt LIKE N'%ก้าน%' OR r.txt LIKE N'%ขาหัก%' OR r.txt LIKE N'%ขาขาด%' OR r.txt LIKE N'%ห่วง%' OR r.txt LIKE N'%เดือย%' OR r.txt LIKE N'%บานพับ%' OR r.txt LIKE N'%ส่วนประกอบ%' OR r.txt LIKE N'%หลอด%' THEN 'part'
       WHEN r.txt LIKE N'%ขัด%' OR r.txt LIKE N'%ไม่เงา%' OR r.txt LIKE N'%คราบ%' OR r.txt LIKE N'%ฝ้า%' OR r.txt LIKE N'%ดำ%' OR r.txt LIKE N'%ขี้ดิน%' OR r.txt LIKE N'%ขี้ยา%' OR r.txt LIKE N'%กาวเลอะ%' OR r.txt LIKE N'%สีเลอะ%' THEN 'polish'
       WHEN r.txt LIKE N'%ตัวเรือน%' OR r.txt LIKE N'%ต/ร%' OR r.txt LIKE N'%ตร.%' OR r.txt LIKE N'%น้ำประสาน%' OR r.txt LIKE N'%หล่อไม่เต็ม%' OR r.txt LIKE N'%ขอบ%' OR r.txt LIKE N'%ซอก%' OR r.txt LIKE N'%เม็ดเงิน%' OR r.txt LIKE N'%เป็นรู%' OR r.txt LIKE N'%ผุ%' OR r.txt LIKE N'%ขนแมว%' OR r.txt LIKE N'%เป็นเส้น%' OR r.txt LIKE N'%เป็นเม็ด%' THEN 'body'
       ELSE NULL END AS cat
INTO #rm
FROM #b q JOIN JobMPrint m ON m.JobBarcode = q.Jobbarcode AND m.Num = q.Num
CROSS APPLY (SELECT m.Remark1 AS txt UNION ALL SELECT m.Remark2 UNION ALL SELECT m.Remark3
             UNION ALL SELECT m.Remark4 UNION ALL SELECT m.Remark5 UNION ALL SELECT m.Remark6) r
WHERE LTRIM(ISNULL(r.txt, '')) <> '' AND q.Lotno <> '';

-- defect category -> step where it is made (body: หล่อ or แต่ง)
SELECT 'plating' AS cat, 5 AS jt INTO #cm
UNION ALL SELECT 'stone', 4 UNION ALL SELECT 'part', 2 UNION ALL SELECT 'polish', 3 UNION ALL SELECT 'body', 1 UNION ALL SELECT 'body', 2;

SELECT o.idQC, o.JobType, COUNT(DISTINCT o.billnumber) AS esc_bills
FROM #rm r
CROSS APPLY (SELECT TOP 1 ob.billnumber, ob.idQC, ob.JobType, ob.ok, ob.mdate FROM #b ob JOIN #cm c ON c.cat = r.cat AND c.jt = ob.JobType
             WHERE ob.Lotno = r.Lotno AND ob.mdate < r.mdate AND ob.mdate >= DATEADD(day, -45, r.mdate) ORDER BY ob.mdate DESC) o
WHERE r.cat IN ('plating', 'stone', 'part', 'polish', 'body')
  AND NOT EXISTS (SELECT 1 FROM #cm c2 WHERE c2.cat = r.cat AND c2.jt = r.JobType)
  AND o.ok > 0 AND o.mdate < @o
  AND NOT EXISTS (SELECT 1 FROM #rm r2 WHERE r2.billnumber = o.billnumber AND r2.cat = r.cat)
GROUP BY o.idQC, o.JobType;

-- 4 workdays (user 2026-11-18: some people are often absent): factory QC working days = days on which Department Q
--   keyed at least 50 bills (a few bills on a holiday do not count); a person's attendance = own active days / these days
SELECT d, COUNT(*) AS bills FROM #b GROUP BY d HAVING COUNT(*) >= 50 ORDER BY d;
-- 5 persondays: active days per person with their bill count (a day with only a handful of bills is a partial day)
SELECT idQC, d, COUNT(*) AS bills FROM #b GROUP BY idQC, d;
-- 6 std
SELECT JobType, bk, std_min, n FROM #std
UNION ALL SELECT 0, 0, @all, (SELECT COUNT(*) FROM #g);

DROP TABLE #b; DROP TABLE #g; DROP TABLE #std; DROP TABLE #rm; DROP TABLE #cm;
