/* Dispatch Brain - QC remarks written on bills (READ-ONLY, SQL Server 2008 R2)
   The QC officer can write up to 6 remarks with a quantity on each bill: JobMPrint.Remark1..6 / Qty_Remark1..6
   (e.g. "ตัวเรือนเป็นรู", "ก้านหัก/ก้านร้าว/ก้านแตก"). IMPORTANT: a remark can appear on a bill whose pieces were
   all accepted as OK - those defects are invisible in the RT/EP/DM quantities, so they are counted here.
   JobBillCondition (183 rows) is the standard remark list; QC also types free text (about a third of lines),
   so the app maps unmatched text by keyword (web/defect_categories.json).
   Result sets:
     1 by_emp  - EmpCode x JobType x remark text, last 180 days of new jobs: lines/qty, and the subset on
                 bills with no RT/EP/DM at all (ok_lines / ok_qty = "usable but QC noted a defect")
     2 by_step - the same totals per JobType for the whole factory (context / averages)
     3 codes   - the standard remark list */
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @since datetime;
SET @since = DATEADD(day, -180, GETDATE());

IF OBJECT_ID('tempdb..#rm') IS NOT NULL DROP TABLE #rm;

SELECT h.EmpCode, h.JobType, r.txt,
       CASE WHEN ISNULL(m.RtTtl,0) + ISNULL(m.EpTtl,0) + ISNULL(m.DmTtl,0) = 0 THEN 1 ELSE 0 END AS ok_only,
       ISNULL(r.qty, 0) AS qty
INTO #rm
FROM JobMPrint m
JOIN JobDetail d ON d.JobBarcode = m.JobBarcode
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
CROSS APPLY (SELECT m.Remark1 AS txt, m.Qty_Remark1 AS qty
             UNION ALL SELECT m.Remark2, m.Qty_Remark2
             UNION ALL SELECT m.Remark3, m.Qty_Remark3
             UNION ALL SELECT m.Remark4, m.Qty_Remark4
             UNION ALL SELECT m.Remark5, m.Qty_Remark5
             UNION ALL SELECT m.Remark6, m.Qty_Remark6) r
WHERE m.mDate >= @since AND ISNULL(r.txt, '') <> ''
  AND h.ChkReturn = 1 AND h.BillCancel = 0;

-- 1 by_emp
SELECT EmpCode, JobType, LTRIM(RTRIM(txt)) AS txt,
       COUNT(*) AS lines_, SUM(qty) AS qty,
       SUM(ok_only) AS ok_lines, SUM(CASE WHEN ok_only = 1 THEN qty ELSE 0 END) AS ok_qty
FROM #rm
GROUP BY EmpCode, JobType, LTRIM(RTRIM(txt));

-- 2 by_step
SELECT JobType, LTRIM(RTRIM(txt)) AS txt,
       COUNT(*) AS lines_, SUM(qty) AS qty,
       SUM(ok_only) AS ok_lines, SUM(CASE WHEN ok_only = 1 THEN qty ELSE 0 END) AS ok_qty
FROM #rm
GROUP BY JobType, LTRIM(RTRIM(txt));

-- 3 codes (standard remark master)
SELECT LTRIM(RTRIM(IdNo)) AS code, LTRIM(RTRIM(CAST(Detail AS nvarchar(400)))) AS txt
FROM JobBillCondition;

DROP TABLE #rm;
