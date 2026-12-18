/* Dispatch Brain - QC inflow (READ-ONLY, SQL Server 2008 R2)
   Result sets:
     1 queue      - craftsman returns received (JobKeep) that have no bill/QC yet, any age, with team + pile (queue/old/sent)
     2 staff      - QC people (JobBillQcName Department Q, not cancelled) active in last 14 days
     3 skill      - QC x JobType last 90 days: bills, qty, bills with RT/EP/DM found, active days
     4 today      - bills already QC'd today per QC x step x lot size band
     5 rotation   - QC x craftsman bills in last 7 days
     6 flow       - per day, last 28 days (not today): returns received (in) vs bills QC'd by Department Q (out) - for the OT plan
     7 rush       - user 2026-11-18: ชุบ / ตัวเรือนสำเร็จ bills of the last 90 days by QC x step x urgent x lot size x earring:
                    bills and bills where QC found something (RT/EP/DM or a remark). urgent = QC day is 1 day or less before
                    the Packing finish date (OrdOrder.SeldDate1) or after it. Staff said big earring lots are passed without a
                    real check when shipping is waiting; the page compares each person's find rate on urgent vs normal work. */
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @today datetime;
SET @today = CAST(CONVERT(varchar(10), GETDATE(), 120) AS datetime);

-- 1 queue
-- user 2026-11-12 (QC staff: "our backlog is lower than yours"): one row per receipt not yet billed, any age, with
--   team = JobHead.UserName (the dispatch team, e.g. TEAMA - the old program's report is per team)
--   pile = 'queue' -> QC work now
--          'old'   -> received more than 30 days ago and never billed (old program still lists these - QC lead clears them)
--          'sent'  -> the lot was sent on to another step after the receipt with enough pieces that no QC bill explains:
--                     the pieces went on without the QC bill being keyed (was: any later ticket hid the receipt, which
--                     also hid receipts when only another batch of the lot moved on, e.g. 701 pcs of Lot 2600013561)
SELECT k.JobBarcode, k.Num, k.EmpCode, k.JobType, k.TtQty AS kqty, k.TtlWg, k.mdate, k.OrderNo, k.Lotno, k.Article, k.DocNo, LTRIM(RTRIM(ISNULL(k.CustCode, ''))) AS cust
INTO #k
FROM JobKeep k
LEFT JOIN JobDetail jd ON jd.JobBarcode = k.JobBarcode
WHERE ISNULL(k.NOtQC, 0) = 0
  AND ISNULL(jd.JobClose, 0) = 0
  AND k.TtQty > 0
  AND NOT EXISTS (SELECT 1 FROM JobBill b WHERE b.JobBarcode = k.JobBarcode AND b.Num = k.Num)
  -- billed later under another receipt round -> already handled
  AND NOT EXISTS (SELECT 1 FROM JobBill b WHERE b.JobBarcode = k.JobBarcode AND b.BillDate >= k.mdate);

SELECT k.*, ISNULL(jd.TtQty, 0) AS jd_qty,
       ISNULL((SELECT SUM(ISNULL(b.OkTtl, 0) + ISNULL(b.RtTtl, 0) + ISNULL(b.EpTtl, 0) + ISNULL(b.DmTtl, 0))
               FROM JobBill b WHERE b.JobBarcode = k.JobBarcode), 0) AS billed,
       (SELECT SUM(k2.TtQty) FROM JobKeep k2 WHERE k2.JobBarcode = k.JobBarcode AND k2.mdate <= k.mdate) AS kept_cum
INTO #k2
FROM #k k LEFT JOIN JobDetail jd ON jd.JobBarcode = k.JobBarcode;

SELECT k.*,
       -- pieces sent to another step after the receipt, minus the pieces QC billed for this lot and step since then
       ISNULL((SELECT SUM(d2.TtQty) FROM JobDetail d2 JOIN JobHead h2 ON h2.DocNo = d2.DocNo AND h2.EmpCode = d2.EmpCode
               WHERE d2.LotNo = k.Lotno AND h2.BillCancel = 0 AND h2.JobType <> k.JobType AND d2.mDate > k.mdate
                 AND h2.ChkAccount = 0 AND h2.ChkAccountNot = 0), 0) AS sent_after,
       ISNULL((SELECT SUM(ISNULL(b.OkTtl, 0)) FROM JobBill b JOIN JobDetail d3 ON d3.JobBarcode = b.JobBarcode
               JOIN JobHead h3 ON h3.DocNo = d3.DocNo AND h3.EmpCode = d3.EmpCode
               WHERE d3.LotNo = k.Lotno AND h3.JobType = k.JobType AND b.BillDate >= k.mdate), 0) AS billed_after,
       -- user 2026-12-03: the first later-step ticket after the receipt and the dispatch team that opened it (who sent it on)
       (SELECT TOP 1 h2.DocNo FROM JobDetail d2 JOIN JobHead h2 ON h2.DocNo = d2.DocNo AND h2.EmpCode = d2.EmpCode
         WHERE d2.LotNo = k.Lotno AND h2.BillCancel = 0 AND h2.JobType <> k.JobType AND d2.mDate > k.mdate
           AND h2.ChkAccount = 0 AND h2.ChkAccountNot = 0 ORDER BY d2.mDate) AS next_doc,
       (SELECT TOP 1 LTRIM(RTRIM(ISNULL(h2.UserName, ''))) FROM JobDetail d2 JOIN JobHead h2 ON h2.DocNo = d2.DocNo AND h2.EmpCode = d2.EmpCode
         WHERE d2.LotNo = k.Lotno AND h2.BillCancel = 0 AND h2.JobType <> k.JobType AND d2.mDate > k.mdate
           AND h2.ChkAccount = 0 AND h2.ChkAccountNot = 0 ORDER BY d2.mDate) AS next_team
INTO #k3
FROM #k2 k
-- receipts keyed twice (2nd round repeats pieces already QC'd) / job fully billed / bills cover the receipts so far
WHERE k.billed < 0.98 * k.jd_qty AND k.kept_cum > k.billed + 0.001;

SELECT k.JobBarcode, CAST(k.Num AS varchar(10)) AS Num, k.EmpCode,
       LTRIM(RTRIM(ISNULL(e.TitleName, '') + ISNULL(e.Name, ''))) AS emp_name,
       k.JobType,
       -- pieces still to QC: this receipt, at most what the job has not been billed for yet
       CASE WHEN k.jd_qty <= 0 THEN k.kqty WHEN k.kqty < k.jd_qty - k.billed THEN k.kqty ELSE k.jd_qty - k.billed END AS TtQty,
       k.TtlWg, CONVERT(varchar(16), k.mdate, 120) AS recv_dt,
       k.OrderNo, k.Lotno, k.Article, k.cust,   -- user 2026-11-12: customer code
       -- user 2026-11-10: bill (job ticket) no., item no. and product photo, same photo rule as Control Tower
       jd.DocNo AS doc_no,
       (SELECT MAX(l.ListNo) FROM OrdLotno l WHERE l.LotNo = k.Lotno) AS list_no,
       COALESCE(NULLIF(LTRIM(RTRIM((SELECT MAX(c.picture) FROM CPriceSale c WHERE c.Barcode = jd.Barcode AND jd.Barcode <> ''))), ''),
                NULLIF(LTRIM(RTRIM((SELECT MAX(p.Picture_scale) FROM CProfile p WHERE p.Article = k.Article))), '')) AS picture,
       -- due = production finish date OrdOrder.OrderDate (user 2026-11-09), SeldDate1 = Packing finish (fallback)
       (SELECT CONVERT(varchar(10), MIN(CASE WHEN o.OrderDate IS NOT NULL AND ABS(DATEDIFF(day, o.OrderDate, o.SeldDate1)) <= 30
                                             THEN o.OrderDate ELSE o.SeldDate1 END), 120) FROM OrdOrder o WHERE o.Ordno = k.OrderNo) AS seld1,
       LTRIM(RTRIM(ISNULL(h.UserName, ''))) AS team,
       CASE WHEN k.mdate < DATEADD(day, -30, @today) THEN 'old'
            WHEN k.sent_after - k.billed_after >= 0.98 * k.kqty AND k.sent_after > 0 THEN 'sent'
            -- user 2026-12-03: dispatchers send pieces on without closing the QC bill (QC "backlog" not trustworthy).
            -- The lot went on to another step AND QC billed later batches of this lot+step after this receipt -> this
            -- receipt was passed over; not QC work, listed for the QC lead to clear
            WHEN k.sent_after > 0 AND k.billed_after > 0 THEN 'moved'
            ELSE 'queue' END AS pile,
       k.sent_after, k.billed_after, k.next_doc, k.next_team
FROM #k3 k
LEFT JOIN TEmpProfile e ON e.EmpCode = k.EmpCode
LEFT JOIN JobDetail jd ON jd.JobBarcode = k.JobBarcode
LEFT JOIN JobHead h ON h.DocNo = jd.DocNo AND h.EmpCode = jd.EmpCode;
DROP TABLE #k; DROP TABLE #k2; DROP TABLE #k3;

-- 2 staff
SELECT n.idQC, LTRIM(RTRIM(n.name)) AS name,
       COUNT(qc.billnumber) AS bills14,
       COUNT(DISTINCT CONVERT(varchar(10), qc.mdate, 120)) AS days14
FROM JobBillQcName n
JOIN JobBillQc qc ON qc.idQC = n.idQC AND qc.mdate >= DATEADD(day, -14, @today)
WHERE n.Department = 'Q' AND ISNULL(n.cancel, 0) = 0
GROUP BY n.idQC, n.name;

-- 3 skill
SELECT qc.idQC, h.JobType, COUNT(*) AS bills, SUM(qc.Qty) AS qty,
       SUM(CASE WHEN ISNULL(qc.RtQty, 0) + ISNULL(qc.EpQty, 0) + ISNULL(qc.DmQty, 0) > 0 THEN 1 ELSE 0 END) AS flagged,
       COUNT(DISTINCT CONVERT(varchar(10), qc.mdate, 120)) AS days
FROM JobBillQc qc
JOIN JobBill b ON b.Billnumber = qc.billnumber
JOIN JobHead h ON h.DocNo = b.DocNo AND h.EmpCode = b.EmpCode
WHERE qc.mdate >= DATEADD(day, -90, @today)
GROUP BY qc.idQC, h.JobType;

-- 4 today (user 2026-11-27: by step x lot size so the page can count standard minutes, not bills;
--   bk = the lot-size bands of qc_kpi.sql set 6 std)
SELECT qc.idQC, ISNULL(h.JobType, 0) AS JobType,
       CASE WHEN ISNULL(qc.Qty, 0) <= 5 THEN 1 WHEN qc.Qty <= 20 THEN 2 WHEN qc.Qty <= 100 THEN 3 WHEN qc.Qty <= 500 THEN 4 ELSE 5 END AS bk,
       COUNT(*) AS bills_today, SUM(ISNULL(qc.Qty, 0)) AS qty_today
FROM JobBillQc qc
LEFT JOIN JobBill b ON b.Billnumber = qc.billnumber
LEFT JOIN JobHead h ON h.DocNo = b.DocNo AND h.EmpCode = b.EmpCode
WHERE qc.mdate >= @today
GROUP BY qc.idQC, ISNULL(h.JobType, 0),
         CASE WHEN ISNULL(qc.Qty, 0) <= 5 THEN 1 WHEN qc.Qty <= 20 THEN 2 WHEN qc.Qty <= 100 THEN 3 WHEN qc.Qty <= 500 THEN 4 ELSE 5 END;

-- 5 rotation
SELECT qc.idQC, b.EmpCode, COUNT(*) AS bills
FROM JobBillQc qc
JOIN JobBill b ON b.Billnumber = qc.billnumber
WHERE qc.mdate >= DATEADD(day, -7, @today)
GROUP BY qc.idQC, b.EmpCode;

-- 6 flow (user 2026-11-09: OT plan)
SELECT 'in' AS kind, CONVERT(varchar(10), k.mdate, 120) AS d, COUNT(*) AS n
FROM JobKeep k
WHERE k.mdate >= DATEADD(day, -28, @today) AND k.mdate < @today AND ISNULL(k.NOtQC, 0) = 0
GROUP BY CONVERT(varchar(10), k.mdate, 120)
UNION ALL
SELECT 'out', CONVERT(varchar(10), qc.mdate, 120), COUNT(*)
FROM JobBillQc qc JOIN JobBillQcName n ON n.idQC = qc.idQC AND n.Department = 'Q'
WHERE qc.mdate >= DATEADD(day, -28, @today) AND qc.mdate < @today
GROUP BY CONVERT(varchar(10), qc.mdate, 120);

-- 7 rush (user 2026-11-18): did QC really check urgent ชุบ / ตัวเรือนสำเร็จ work?
IF OBJECT_ID('tempdb..#rush') IS NOT NULL DROP TABLE #rush;
SELECT qc.idQC, LTRIM(RTRIM(n.name)) AS name, h.JobType, ISNULL(qc.Qty, 0) AS qty, CAST(CONVERT(varchar(10), qc.mdate, 120) AS datetime) AS qday,
       CASE WHEN ISNULL(qc.RtQty, 0) + ISNULL(qc.EpQty, 0) + ISNULL(qc.DmQty, 0) > 0
              OR ISNULL(m.Remark1, '') + ISNULL(m.Remark2, '') + ISNULL(m.Remark3, '') <> '' THEN 1 ELSE 0 END AS found,
       CASE WHEN t.EDesArt LIKE '%EAR%' THEN 1 ELSE 0 END AS ear,
       (SELECT MAX(k.OrderNo) FROM JobKeep k WHERE k.JobBarcode = qc.Jobbarcode) AS ordno
INTO #rush
FROM JobBillQc qc
JOIN JobBillQcName n ON n.idQC = qc.idQC AND n.Department = 'Q'
JOIN JobBill b ON b.Billnumber = qc.billnumber
JOIN JobHead h ON h.DocNo = b.DocNo AND h.EmpCode = b.EmpCode
LEFT JOIN CTypeArticle t ON t.ArtCode = b.ArtCode
LEFT JOIN JobMPrint m ON m.JobBarcode = qc.Jobbarcode AND m.Num = qc.Num
WHERE qc.mdate >= DATEADD(day, -90, @today) AND qc.mdate < @today AND h.JobType IN (5, 6);
SELECT r.idQC, r.name, r.JobType, x.urgent, CASE WHEN r.qty >= 100 THEN 1 ELSE 0 END AS big, r.ear,
       COUNT(*) AS bills, SUM(r.found) AS found, SUM(r.qty) AS qty
FROM #rush r
LEFT JOIN OrdOrder o ON o.Ordno = r.ordno
CROSS APPLY (SELECT CASE WHEN o.SeldDate1 IS NULL THEN NULL WHEN DATEDIFF(day, r.qday, o.SeldDate1) <= 1 THEN 1 ELSE 0 END AS urgent) x
WHERE x.urgent IS NOT NULL
GROUP BY r.idQC, r.name, r.JobType, x.urgent, CASE WHEN r.qty >= 100 THEN 1 ELSE 0 END, r.ear;
DROP TABLE #rush;
