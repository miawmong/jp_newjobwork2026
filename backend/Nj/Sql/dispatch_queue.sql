/* Dispatch Brain - outflow queue (READ-ONLY, SQL Server 2008 R2 compatible)
   @days = integer parameter (queue look-back days; the original program used 45).
   Result sets:
     1 queue      - work waiting for its next step
                    READY   = OK pieces billed/QC'd, next step not yet ordered (no JobStep for bill)
                    ORDERED = next step ordered (JobStep jobstep=1) but no job dispatched yet
                    finished lots / orders are excluded (user 2026-11-03, same rule as Control Tower):
                      - lot fully packed (KP qty >= OrdLotno qty), including rework opened after packing
                      - lot shipped on a sent export invoice (ExHMInv.InvSend = 1, not cancelled)
                      - order fully packed, or >= 95% of the order exported
                      - ขึ้นแบบใหม่ on a lot >= 90% packed (0.3% ever ordered forward)
     2 lot_steps  - per lot: step types done (d1..d7), step types Center priced (p1..p7),
                    dmask = 2^JobNum of every step the lot has started (input of the learned route model)
     3 orders     - due date per order (OrdOrder.SeldDate1 = agreed due date), DelDate for info,
                    kind = 'sample' | 'order' from the ticket type OrdHOrder.OrdType
     4 continuity - last craftsman per Article x JobType (365 days)
     5 jobgroup   - JobNum -> JobType/name reference
     6 lot_jobs   - all jobs of the queued lots (150 days): step, craftsman, date, new/repair
     7 lot_remarks - QC remarks on bills of the queued lots (90 days): open defects that must be repaired
     8 hidden     - count of queue rows left out because the lot / order is finished, per reason
   JobType: 1 หล่อ 2 แต่ง 3 ขัด 4 ฝัง 5 ชุบ 6 ตัวเรือนสำเร็จ 7 ขึ้นแบบใหม่ */
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @since datetime;
SET @since = DATEADD(day, -@days, CAST(CONVERT(varchar(10), GETDATE(), 120) AS datetime));

IF OBJECT_ID('tempdb..#q') IS NOT NULL DROP TABLE #q;

SELECT CAST('READY' AS varchar(10)) AS src, CAST(b.Billnumber AS int) AS Billnumber, b.JobBarcode, CAST(b.Num AS varchar(10)) AS Num, b.Lotno, b.Article,
       h.JobType AS cur_type, h.JobNum AS cur_jobnum, h.EmpCode AS src_emp,
       b.BillDate AS ready_dt, b.OkTtl AS qty, b.OkWg AS wg, d.OrderNo, d.CustCode,
       CAST(NULL AS int) AS chosen_jobnum, CAST(NULL AS varchar(100)) AS chosen_by,
       CAST(CASE WHEN h.ChkReturn = 1 THEN 'new' WHEN h.ChkAccount = 1 THEN 'charged' ELSE 'free' END AS varchar(10)) AS cur_kind,
       h.JobDate AS job_dt
INTO #q
FROM JobBill b
JOIN JobHead h ON h.DocNo = b.DocNo AND h.EmpCode = b.EmpCode
JOIN JobDetail d ON d.JobBarcode = b.JobBarcode
WHERE b.BillDate >= @since
  -- new work, and pieces coming back from a repair job (they go on to redo later steps: user 2026-09-18)
  AND (h.ChkReturn = 1 OR h.ChkAccount = 1 OR h.ChkAccountNot = 1) AND h.BillCancel = 0
  AND b.OkTtl > 0
  AND ISNULL(b.SendPack, 0) = 0 AND ISNULL(b.SendStock, 0) = 0
  AND NOT EXISTS (SELECT 1 FROM JobBill_SendStock ss WHERE ss.billnumber = b.Billnumber)
  AND NOT EXISTS (SELECT 1 FROM JobStep s WHERE s.Jobbarcode = b.JobBarcode AND s.Numbill = b.Num)
  -- "สั่งต่อ" is often not recorded per bill: if the lot already got a job of another step on/after
  -- this bill date, the pieces have moved on (80% of unmatched bills), so it is not waiting
  AND NOT EXISTS (SELECT 1 FROM JobDetail d2
                  JOIN JobHead h2 ON h2.DocNo = d2.DocNo AND h2.EmpCode = d2.EmpCode
                  WHERE d2.LotNo = b.Lotno AND h2.BillCancel = 0 AND h2.JobType <> h.JobType
                    AND d2.JobBarcode <> b.JobBarcode
                    AND h2.JobDate >= CAST(CONVERT(varchar(10), b.BillDate, 120) AS datetime));

INSERT INTO #q
SELECT 'ORDERED', NULL, s.Jobbarcode, CAST(s.Numbill AS varchar(10)), s.Lotno, d.Article,
       h.JobType, h.JobNum, h.EmpCode,
       s.mdate, s.Qty, s.Wg, d.OrderNo, d.CustCode,
       s.Jobnum, s.UserName,
       CASE WHEN h.ChkReturn = 1 THEN 'new' WHEN h.ChkAccount = 1 THEN 'charged' WHEN h.ChkAccountNot = 1 THEN 'free' ELSE 'new' END,
       h.JobDate
FROM JobStep s
JOIN JobDetail d ON d.JobBarcode = s.Jobbarcode
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
WHERE s.jobstep = 1 AND s.mdate >= @since
  AND ISNULL(s.Jobbarcode1, '') = ''
  AND NOT EXISTS (SELECT 1 FROM JobDetail d2
                  JOIN JobHead h2 ON h2.DocNo = d2.DocNo AND h2.EmpCode = d2.EmpCode
                  WHERE d2.LotNo = s.Lotno AND d2.JobNum = s.Jobnum
                    AND h2.JobDate >= CAST(CONVERT(varchar(10), s.mdate, 120) AS datetime)
                    AND h2.BillCancel = 0);

-- packing per lot: KP qty vs order lot qty, and the day the lot became fully packed
IF OBJECT_ID('tempdb..#pe') IS NOT NULL DROP TABLE #pe;
IF OBJECT_ID('tempdb..#pk') IS NOT NULL DROP TABLE #pk;
SELECT b.Lotno, ISNULL(ss.mdateSend, b.BillDate) AS pk_dt, ss.ttqty
INTO #pe
FROM JobBill_SendStock ss JOIN JobBill b ON b.Billnumber = ss.billnumber
WHERE ss.SendType = 'KP' AND b.Lotno IN (SELECT Lotno FROM #q);
SELECT ol.LotNo, ol.lot_qty, ISNULL((SELECT SUM(e.ttqty) FROM #pe e WHERE e.Lotno = ol.LotNo), 0) AS packed,
       (SELECT CAST(CONVERT(varchar(10), MIN(e.pk_dt), 120) AS datetime) FROM #pe e WHERE e.Lotno = ol.LotNo
          AND (SELECT SUM(e2.ttqty) FROM #pe e2 WHERE e2.Lotno = e.Lotno AND e2.pk_dt <= e.pk_dt) >= ol.lot_qty) AS full_dt
INTO #pk
FROM (SELECT LotNo, SUM(ISNULL(TtQty, 0)) AS lot_qty FROM OrdLotno WHERE LotNo IN (SELECT Lotno FROM #q) GROUP BY LotNo) ol
WHERE ol.lot_qty > 0;

-- finished lots / orders (user 2026-11-03: work on these is no longer needed and must not be shown)
--   lot fully packed (KP >= lot qty)                     -> also rework opened after packing (was shown as งานคืนหลังแพ็ค)
--   lot shipped: on a sent, not cancelled export invoice, exported qty >= lot qty, or exported and fully packed
--   order fully packed (KP of all lots >= order qty) or >= 95% of the order qty exported
--   (user 2026-11-09) Export opens and "sends" the invoice ahead on the shipping day while work is still in the factory
--   (orders 26000684-686), so an export hides a waiting job only when it is settled: invoice 7+ days old, the waiting bill is
--   older than the invoice, and the lot (lot rule) / order (order rule) got no job dispatched on or after the invoice date.
IF OBJECT_ID('tempdb..#ex') IS NOT NULL DROP TABLE #ex;
IF OBJECT_ID('tempdb..#oq') IS NOT NULL DROP TABLE #oq;
SELECT x.OrderNo, x.LotNo, SUM(ISNULL(x.TtQty, 0)) AS exp_qty, MAX(CAST(CONVERT(varchar(10), xh.InvDate, 120) AS datetime)) AS exp_dt
INTO #ex
FROM ExDMInv x JOIN ExHMInv xh ON xh.MInvNo = x.MInvNo
WHERE xh.InvSend = 1 AND ISNULL(xh.Cancel, 0) = 0 AND x.OrderNo IN (SELECT OrderNo FROM #q)
GROUP BY x.OrderNo, x.LotNo;
SELECT o.OrderNo,
       ISNULL((SELECT SUM(ISNULL(l.TtQty, 0)) FROM OrdLotno l WHERE l.OrderNo = o.OrderNo AND ISNULL(l.Cancel, 0) = 0), 0) AS ord_qty,
       ISNULL((SELECT SUM(ss.ttqty) FROM JobBill_SendStock ss JOIN JobBill b ON b.Billnumber = ss.billnumber
                 JOIN OrdLotno l ON l.LotNo = b.Lotno
               WHERE ss.SendType = 'KP' AND l.OrderNo = o.OrderNo AND ISNULL(l.Cancel, 0) = 0), 0) AS ord_packed,
       ISNULL((SELECT SUM(e.exp_qty) FROM #ex e WHERE e.OrderNo = o.OrderNo), 0) AS ord_exp,
       (SELECT MAX(e.exp_dt) FROM #ex e WHERE e.OrderNo = o.OrderNo) AS ord_exp_dt
INTO #oq
FROM (SELECT DISTINCT OrderNo FROM #q) o;

-- speed 2026-12-01 (this step was 8 s): orders / lots with NEW work dispatched or billed in the last 7 days, found once
-- instead of a nested JobDetail + JobBill look-up per queue row
IF OBJECT_ID('tempdb..#rec') IS NOT NULL DROP TABLE #rec;
SELECT DISTINCT x.OrderNo, x.LotNo
INTO #rec
FROM (SELECT d.OrderNo, d.LotNo FROM JobHead h JOIN JobDetail d ON d.DocNo = h.DocNo AND d.EmpCode = h.EmpCode
      WHERE h.JobDate >= DATEADD(day, -7, GETDATE()) AND h.BillCancel = 0 AND h.ChkAccount = 0 AND h.ChkAccountNot = 0
      UNION ALL
      SELECT d.OrderNo, d.LotNo FROM JobBill b JOIN JobDetail d ON d.JobBarcode = b.JobBarcode
      JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
      WHERE b.BillDate >= DATEADD(day, -7, GETDATE()) AND h.BillCancel = 0 AND h.ChkAccount = 0 AND h.ChkAccountNot = 0) x
WHERE x.OrderNo IN (SELECT OrderNo FROM #q) OR x.LotNo IN (SELECT Lotno FROM #q);

IF OBJECT_ID('tempdb..#qf') IS NOT NULL DROP TABLE #qf;
SELECT q.*, pk.packed AS lot_packed, pk.lot_qty, pk.full_dt,
       ISNULL((SELECT SUM(e.exp_qty) FROM #ex e WHERE e.LotNo = q.Lotno), 0) AS lot_exp,
       oq.ord_qty, oq.ord_packed, oq.ord_exp,
       CAST(CASE
         -- settled = new production has stopped: the waiting bill is 7+ days old (or comes from a repair job) and no NEW job of
         -- the order / lot was dispatched or billed in the last 7 days. Repair jobs after shipment are rework of shipped pieces
         -- (26000539: invoice 28 Sep, new work billed up to 3 Oct, then free repairs only - finished, user 2026-11-09)
         WHEN ISNULL(oq.ord_qty, 0) > 0 AND oq.ord_exp >= 0.95 * oq.ord_qty
           AND oq.ord_exp_dt <= DATEADD(day, -7, GETDATE()) AND (q.ready_dt <= DATEADD(day, -7, GETDATE()) OR q.cur_kind <> 'new')
           AND NOT EXISTS (SELECT 1 FROM #rec r WHERE r.OrderNo = q.OrderNo) THEN 'order_exported'
         WHEN ((SELECT SUM(e.exp_qty) FROM #ex e WHERE e.LotNo = q.Lotno) >= ISNULL(pk.lot_qty, 1e9)
           AND (SELECT MAX(e.exp_dt) FROM #ex e WHERE e.LotNo = q.Lotno) <= DATEADD(day, -7, GETDATE())
           AND (q.ready_dt <= DATEADD(day, -7, GETDATE()) OR q.cur_kind <> 'new')
           AND NOT EXISTS (SELECT 1 FROM #rec r WHERE r.LotNo = q.Lotno))
           OR (pk.full_dt IS NOT NULL AND EXISTS (SELECT 1 FROM #ex e WHERE e.LotNo = q.Lotno)) THEN 'lot_exported'
         WHEN pk.full_dt IS NOT NULL THEN 'lot_packed'
         WHEN ISNULL(oq.ord_qty, 0) > 0 AND oq.ord_packed >= oq.ord_qty THEN 'order_packed'
         WHEN q.cur_type = 7 AND ISNULL(pk.packed, 0) >= 0.9 * ISNULL(pk.lot_qty, 1e9) THEN 'model_on_packed_lot'
         ELSE '' END AS varchar(20)) AS done_reason
INTO #qf
FROM #q q
LEFT JOIN #pk pk ON pk.LotNo = q.Lotno
LEFT JOIN #oq oq ON oq.OrderNo = q.OrderNo;

-- 1 queue (after_pack is always 0 now: rework after full packing is not shown; kept for the page)
SELECT q.src, q.Billnumber, q.JobBarcode, q.Num, q.Lotno, q.Article, q.cur_type, q.cur_jobnum, q.src_emp,
       CONVERT(varchar(16), q.ready_dt, 120) AS ready_dt, q.qty, q.wg, q.OrderNo, q.CustCode, q.chosen_jobnum, q.chosen_by, q.cur_kind,
       q.lot_packed, CONVERT(varchar(10), q.full_dt, 120) AS lot_full_dt, 0 AS after_pack,
       q.lot_exp, q.ord_qty, q.ord_packed, q.ord_exp,
       -- user 2026-12-01 (master work): labour codes on THIS ticket - 994 แต่งพิมพ์ / 996 ฮั้วพลอย
       CASE WHEN EXISTS (SELECT 1 FROM jobcost_detailjob j9 WHERE j9.jobbarcode = q.JobBarcode AND LTRIM(RTRIM(j9.Jobcode)) = '994') THEN 1 ELSE 0 END AS t994,
       CASE WHEN EXISTS (SELECT 1 FROM jobcost_detailjob j9 WHERE j9.jobbarcode = q.JobBarcode AND LTRIM(RTRIM(j9.Jobcode)) = '996') THEN 1 ELSE 0 END AS t996,
       -- user 2026-11-10: job ticket (bill) no., item no. and product photo (same photo rule as Control Tower / QC queue)
       (SELECT MAX(d.DocNo) FROM JobDetail d WHERE d.JobBarcode = q.JobBarcode) AS doc_no,
       (SELECT MAX(l.ListNo) FROM OrdLotno l WHERE l.LotNo = q.Lotno) AS list_no,
       COALESCE(NULLIF(LTRIM(RTRIM((SELECT MAX(c.picture) FROM CPriceSale c
                                    WHERE c.Barcode = (SELECT MAX(d.Barcode) FROM JobDetail d WHERE d.JobBarcode = q.JobBarcode) AND c.Barcode <> ''))), ''),
                NULLIF(LTRIM(RTRIM((SELECT MAX(p.Picture_scale) FROM CProfile p WHERE p.Article = q.Article))), '')) AS picture
FROM #qf q
WHERE q.done_reason = '';

-- 2 lot_steps
SELECT l.Lotno,
       ISNULL(dn.d1,0) d1, ISNULL(dn.d2,0) d2, ISNULL(dn.d3,0) d3, ISNULL(dn.d4,0) d4, ISNULL(dn.d5,0) d5, ISNULL(dn.d6,0) d6, ISNULL(dn.d7,0) d7,
       ISNULL(pr.p1,0) p1, ISNULL(pr.p2,0) p2, ISNULL(pr.p3,0) p3,
       CASE WHEN ISNULL(pr.p4,0) = 1 OR gm.Lotno IS NOT NULL THEN 1 ELSE 0 END p4,
       ISNULL(pr.p5,0) p5, ISNULL(pr.p6,0) p6, ISNULL(pr.p7,0) p7,
       ol.TtQty AS lot_qty,
       -- user 2026-12-01 (master work): has_gem = the design has stones (CGem) -> แต่ง+ฮั้วพลอย
       CASE WHEN EXISTS (SELECT 1 FROM OrdLotno o9 JOIN CGem g9 ON g9.Barcode = o9.Barcode WHERE o9.LotNo = l.Lotno) THEN 1 ELSE 0 END AS has_gem,
       ISNULL((SELECT MAX(jc.QtySI) FROM JobCost jc WHERE jc.Lotno = l.Lotno), 0) AS qty_si,
       ISNULL((SELECT SUM(POWER(2, x.JobNum)) FROM (
           SELECT DISTINCT h3.JobNum FROM JobDetail d3
           JOIN JobHead h3 ON h3.DocNo = d3.DocNo AND h3.EmpCode = d3.EmpCode
           WHERE d3.LotNo = l.Lotno AND h3.ChkReturn = 1 AND h3.BillCancel = 0) x), 0) AS dmask
FROM (SELECT DISTINCT Lotno FROM #q) l
LEFT JOIN (
    SELECT d.LotNo,
           -- a combined ticket does both its steps (user 2026-12-08): JobNum 2 หล่อ+แต่ง, 4 แต่ง+ขัด, 7 ฝัง+หยอดสี, 9 ขัด+ฝัง, 11 ขัด+ชุบ
           MAX(CASE WHEN h.JobType = 1 OR h.JobNum = 2 THEN 1 ELSE 0 END) d1, MAX(CASE WHEN h.JobType = 2 OR h.JobNum = 2 THEN 1 ELSE 0 END) d2,
           MAX(CASE WHEN h.JobType = 3 OR h.JobNum IN (4, 9, 11) THEN 1 ELSE 0 END) d3, MAX(CASE WHEN h.JobType = 4 OR h.JobNum IN (7, 9) THEN 1 ELSE 0 END) d4,
           MAX(CASE WHEN h.JobType = 5 OR h.JobNum = 11 THEN 1 ELSE 0 END) d5, MAX(CASE WHEN h.JobType = 6 THEN 1 ELSE 0 END) d6,
           MAX(CASE WHEN h.JobType = 7 THEN 1 ELSE 0 END) d7
    FROM JobDetail d JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
    WHERE d.LotNo IN (SELECT Lotno FROM #q) AND h.ChkReturn = 1 AND h.BillCancel = 0
    GROUP BY d.LotNo) dn ON dn.LotNo = l.Lotno
LEFT JOIN (
    SELECT cd.Lotno,
           MAX(CASE WHEN cd.JobType = '1' THEN 1 ELSE 0 END) p1, MAX(CASE WHEN cd.JobType = '2' THEN 1 ELSE 0 END) p2,
           MAX(CASE WHEN cd.JobType = '3' THEN 1 ELSE 0 END) p3, MAX(CASE WHEN cd.JobType = '4' THEN 1 ELSE 0 END) p4,
           MAX(CASE WHEN cd.JobType = '5' THEN 1 ELSE 0 END) p5, MAX(CASE WHEN cd.JobType = '6' THEN 1 ELSE 0 END) p6,
           MAX(CASE WHEN cd.JobType = '7' THEN 1 ELSE 0 END) p7
    FROM JobCost_Detail cd
    WHERE cd.Lotno IN (SELECT Lotno FROM #q) AND cd.JobPrice > 0
    GROUP BY cd.Lotno) pr ON pr.Lotno = l.Lotno
-- stones count as an in-house setting step only as in Control Tower (board.sql): not stones set in wax, not when the
-- finished-piece price (type 6) already includes the stones / pearls (รวมพลอย / รวมมุก / รวมหิน, but "ไม่รวม…" does need setting)
LEFT JOIN (SELECT DISTINCT g.Lotno FROM JobCostGem g
           WHERE g.Lotno IN (SELECT Lotno FROM #q) AND ISNULL(g.JobList, N'') NOT LIKE N'%ฝังในเทียน%'
             -- user 2026-12-08: stones glued (ติดกาว), strung (ร้อยลูกปัด/หิน) or included in the finished price (รวมพลอย / รวมมุก) are
             -- fixed at ตัวเรือนสำเร็จ, not set: no ฝัง step (12-month check: 1,624 of 1,628 such lots never had a ฝัง ticket)
             AND ISNULL(g.JobList, N'') NOT LIKE N'%ติดกาว%' AND ISNULL(g.JobList, N'') NOT LIKE N'ร้อย%'
             AND REPLACE(ISNULL(g.JobList, N''), N'ไม่รวม', N'#') NOT LIKE N'%รวมพลอย%' AND REPLACE(ISNULL(g.JobList, N''), N'ไม่รวม', N'#') NOT LIKE N'%รวมมุก%'
             AND NOT EXISTS (SELECT 1 FROM JobCost_Detail c6 WHERE c6.Lotno = g.Lotno AND LTRIM(RTRIM(c6.JobType)) = '6'
                               AND (REPLACE(c6.JobList, N'ไม่รวม', N'#') LIKE N'%รวมพลอย%' OR REPLACE(c6.JobList, N'ไม่รวม', N'#') LIKE N'%รวมมุก%'
                                    OR REPLACE(c6.JobList, N'ไม่รวม', N'#') LIKE N'%รวมหิน%'))) gm ON gm.Lotno = l.Lotno
LEFT JOIN (SELECT LotNo, MAX(TtQty) TtQty FROM OrdLotno WHERE LotNo IN (SELECT Lotno FROM #q) GROUP BY LotNo) ol ON ol.LotNo = l.Lotno;

-- 3 orders. Due date (user 2026-11-09): OrdOrder.OrderDate = production finish date (the whole order at Packing), column
--   kept as seld1; SeldDate1 = Packing department finish date -> pack_due. OrderDate missing or > 30 days away -> SeldDate1.
SELECT o.Ordno AS OrderNo,
       CONVERT(varchar(10), MIN(CASE WHEN o.OrderDate IS NOT NULL AND ABS(DATEDIFF(day, o.OrderDate, o.SeldDate1)) <= 30
                                     THEN o.OrderDate ELSE o.SeldDate1 END), 120) AS seld1,
       CONVERT(varchar(10), MIN(o.SeldDate1), 120) AS pack_due,
       CONVERT(varchar(10), MIN(oh.DelDate), 120) AS deldate,
       MIN(o.Custcode) AS custcode,
       -- work type (user 2026-11-03): ticket type OrdHOrder.OrdType, names in OrdTypeSale.
       -- sample = 3, 4, 9, 10, 11, 12 (ตั๋วตัวอย่าง ... incl. ZJP showroom S-orders = 10); everything else = order
       MIN(LTRIM(RTRIM(CAST(oh.OrdType AS varchar(10))))) AS ord_type,
       CASE WHEN MIN(LTRIM(RTRIM(CAST(oh.OrdType AS varchar(10))))) IN ('3', '4', '9', '10', '11', '12') THEN 'sample' ELSE 'order' END AS kind
FROM OrdOrder o
LEFT JOIN OrdHOrder oh ON oh.OrderNo = o.Ordno
WHERE o.Ordno IN (SELECT DISTINCT OrderNo FROM #q)
GROUP BY o.Ordno;

-- 4 continuity: last craftsman per Article x JobType
SELECT Article, JobType, EmpCode, CONVERT(varchar(10), JobDate, 120) AS last_dt
FROM (
    SELECT d.Article, h.JobType, h.EmpCode, h.JobDate,
           ROW_NUMBER() OVER (PARTITION BY d.Article, h.JobType ORDER BY h.JobDate DESC, h.DocNo DESC) rn
    FROM JobHead h JOIN JobDetail d ON d.DocNo = h.DocNo AND h.EmpCode = d.EmpCode
    WHERE h.JobDate >= DATEADD(day, -365, GETDATE()) AND h.BillCancel = 0 AND h.ChkReturn = 1
      AND d.Article IN (SELECT DISTINCT Article FROM #q)
) x WHERE rn = 1;

-- 5 jobgroup reference
SELECT JobNum, JobName, Jobtype AS JobType FROM JobGroup;

-- 6 lot_jobs: every job of the queued lots in the last 150 days (new work and repairs), with dates
--    used to (a) close a QC defect once the lot has had the repairing step after the remark,
--    (b) show which craftsman did a step (who the repair goes back to / who is charged)
--    (c) ok = good pieces billed so far: new-work OK at a step vs lot qty + QtySI tells whether pieces coming back
--        from a repair are redoing that step (must be opened as a repair job) or doing it for the first time
SELECT d.LotNo, d.JobBarcode, h.JobType, h.JobNum, h.EmpCode, CONVERT(varchar(16), h.JobDate, 120) AS job_dt, d.TtQty AS qty,
       CASE WHEN h.ChkAccount = 1 THEN 'charged' WHEN h.ChkAccountNot = 1 THEN 'free' ELSE 'new' END AS kind,
       ISNULL((SELECT SUM(b.OkTtl) FROM JobBill b WHERE b.JobBarcode = d.JobBarcode), 0) AS ok
FROM JobDetail d JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
WHERE d.LotNo IN (SELECT Lotno FROM #q) AND h.BillCancel = 0 AND h.JobDate >= DATEADD(day, -150, GETDATE());

-- 7 lot_remarks: QC remarks written on any bill of the queued lots in the last 90 days.
--    Pieces accepted OK with a remark still have to go back and have that defect repaired; the defect stays
--    open for the lot until a job of the repairing step happens after the remark date.
SELECT d.LotNo, m.JobBarcode, CAST(m.Num AS varchar(10)) AS Num, h.JobType AS cur_type, h.JobNum AS cur_jobnum, h.EmpCode AS cur_emp,
       CONVERT(varchar(16), m.mDate, 120) AS remark_dt, LTRIM(RTRIM(r.txt)) AS txt, ISNULL(r.qty, 0) AS qty,
       CASE WHEN ISNULL(m.RtTtl,0) + ISNULL(m.EpTtl,0) + ISNULL(m.DmTtl,0) = 0 THEN 1 ELSE 0 END AS ok_only
FROM JobMPrint m
JOIN JobDetail d ON d.JobBarcode = m.JobBarcode
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
CROSS APPLY (SELECT m.Remark1 AS txt, m.Qty_Remark1 AS qty
             UNION ALL SELECT m.Remark2, m.Qty_Remark2
             UNION ALL SELECT m.Remark3, m.Qty_Remark3
             UNION ALL SELECT m.Remark4, m.Qty_Remark4
             UNION ALL SELECT m.Remark5, m.Qty_Remark5
             UNION ALL SELECT m.Remark6, m.Qty_Remark6) r
WHERE ISNULL(r.txt, '') <> '' AND h.BillCancel = 0
  AND d.LotNo IN (SELECT Lotno FROM #q)
  AND m.mDate >= DATEADD(day, -90, GETDATE());

-- 8 hidden: queue rows left out because the lot / order is finished (shown as a count on the page)
SELECT done_reason AS reason, COUNT(*) AS n, SUM(qty) AS qty, COUNT(DISTINCT OrderNo) AS orders
FROM #qf WHERE done_reason <> ''
GROUP BY done_reason;

-- 9 lot_info (user 2026-11-26: craftsman skills): product description, finish code and Center's job-code names per
--   step of the queued lots - matched against each craftsman's skills (ฮักกี้, เลเซอร์, ชุบทองไมครอน ...)
SELECT l.LotNo, LTRIM(RTRIM(ISNULL(l.EDesFn, ''))) AS finish,
       LTRIM(RTRIM(ISNULL(p.TDesArt, '') + ' ' + ISNULL(p.EDesArt, ''))) AS art_desc,
       ISNULL(l.TtQty, 0) AS lot_qty, ISNULL(l.Wg, 0) AS wg_pc
FROM OrdLotno l
LEFT JOIN CProfile p ON p.Article = (SELECT TOP 1 q.Article FROM #q q WHERE q.Lotno = l.LotNo)
WHERE l.LotNo IN (SELECT Lotno FROM #q);

-- 10 lot_center: Center's priced job codes of the queued lots (JobCost_Detail), one row per lot x step x code
SELECT d.Lotno AS LotNo, LTRIM(RTRIM(d.JobType)) AS JobType, LTRIM(RTRIM(d.Jobcode)) AS code, LTRIM(RTRIM(d.JobList)) AS name
FROM JobCost_Detail d
WHERE d.Lotno IN (SELECT Lotno FROM #q);

-- 11 lot_gems (user 2026-11-27, แผนกพลอย): gems of the design per piece (CGem of the lot's barcode) with the colour name
--    and the stock figure kept in GemStock - the gem department prepares OK pieces x per piece for lots going to ฝัง
SELECT l.LotNo, LTRIM(RTRIM(g.GemCode)) AS gem_code, LTRIM(RTRIM(g.GemColor)) AS color, LTRIM(RTRIM(ISNULL(c.TDesGem, ''))) AS color_th,
       c.GemType AS gem_type, LTRIM(RTRIM(g.GemShape)) AS shape, LTRIM(RTRIM(ISNULL(g.GemBottom, ''))) AS bottom, g.GemSize AS size,
       g.AmountGem AS per, LTRIM(RTRIM(ISNULL(g.JobCode, ''))) AS jobcode, LTRIM(RTRIM(ISNULL(CAST(g.MarkGem AS varchar(200)), ''))) AS mark,
       (SELECT SUM(s.TtStock) FROM GemStock s WHERE s.GemCode = g.GemCode) AS stock
FROM OrdLotno l
JOIN CGem g ON g.Barcode = l.Barcode
LEFT JOIN GemColor c ON c.GemColor = g.GemColor
WHERE l.LotNo IN (SELECT Lotno FROM #q) AND l.Barcode <> '' AND ISNULL(g.AmountGem, 0) > 0;

-- 12 lot_mats (user 2026-11-27, แผนกวัตถุดิบ): materials / findings per piece of the queued lots - the lot's own copy
--    (Job_CMaterial) first, else the design's list (CMaterial) - with the material group (PSKGroup: สร้อย, แป้น, ก้าน ...).
--    Which step picks each one up comes from mat_steps.sql (issue history).
SELECT x.LotNo, x.code, x.name, x.per, x.wg_pc, LTRIM(RTRIM(ISNULL(s.Product_Group, ''))) AS grp,
       LTRIM(RTRIM(ISNULL(g.description, ''))) AS grp_name, LTRIM(RTRIM(ISNULL(s.Unit_Code, ''))) AS unit
FROM (
    SELECT m.Lotno AS LotNo, LTRIM(RTRIM(m.ID)) AS code, LTRIM(RTRIM(CAST(m.Detail AS varchar(200)))) AS name, m.qty AS per, m.wg AS wg_pc
    FROM Job_CMaterial m WHERE m.Lotno IN (SELECT Lotno FROM #q)
    UNION ALL
    SELECT l.LotNo, LTRIM(RTRIM(m.ID)), LTRIM(RTRIM(CAST(m.Detail AS varchar(200)))), m.qty, m.wg
    FROM OrdLotno l JOIN CMaterial m ON m.Barcode = l.Barcode
    WHERE l.LotNo IN (SELECT Lotno FROM #q) AND l.Barcode <> ''
      AND NOT EXISTS (SELECT 1 FROM Job_CMaterial j WHERE j.Lotno = l.LotNo)
) x
LEFT JOIN PSKStock s ON s.Product_Code = x.code
LEFT JOIN PSKGroup g ON g.Product_Group = s.Product_Group
WHERE ISNULL(x.per, 0) > 0;

-- 13 (served as "set12") ขึ้นแบบใหม่ sub-steps already paid on the queued lots (user 2026-12-02): code ticked with a price on
--    a ขึ้นแบบใหม่ bill of the lot (991 แกะแว็กซ์, 992 หล่อแว็ก, 994 แต่งพิมพ์, 999 ปริ้น cad ...), who and when
SELECT d.LotNo, RTRIM(j.Jobcode) AS code, h.EmpCode, CONVERT(varchar(10), MAX(h.JobDate), 120) AS job_dt
FROM JobDetail d
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
JOIN jobcost_detailjob j ON j.jobbarcode = d.JobBarcode AND j.checkcost = 1 AND j.JobPrice > 0
WHERE d.LotNo IN (SELECT Lotno FROM #q) AND h.JobName LIKE N'ขึ้นแบบใหม่%' AND ISNULL(h.BillCancel, 0) = 0
GROUP BY d.LotNo, RTRIM(j.Jobcode), h.EmpCode;

-- 14 (served as "set13") each craftsman's ขึ้นแบบใหม่ sub-step: codes paid on their ขึ้นแบบใหม่ bills of the last 12 months
--    (one craftsman = one sub-step: 1333/1370/2168/2519 = 991, 1358 = 992, 1244/2170 = 994, 2463 = 999, 1032 = 997)
SELECT h.EmpCode, RTRIM(j.Jobcode) AS code, COUNT(*) AS n
FROM JobHead h
JOIN JobDetail d ON d.DocNo = h.DocNo AND d.EmpCode = h.EmpCode
JOIN jobcost_detailjob j ON j.jobbarcode = d.JobBarcode AND j.checkcost = 1 AND j.JobPrice > 0
WHERE h.JobName LIKE N'ขึ้นแบบใหม่%' AND ISNULL(h.BillCancel, 0) = 0 AND h.JobDate >= DATEADD(month, -12, GETDATE())
GROUP BY h.EmpCode, RTRIM(j.Jobcode);

DROP TABLE #q;
DROP TABLE #pe;
DROP TABLE #pk;
DROP TABLE #ex;
DROP TABLE #oq;
DROP TABLE #qf;
