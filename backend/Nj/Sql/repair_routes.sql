/* Dispatch Brain - who does repair work (READ-ONLY, SQL Server 2008 R2)
   Pieces accepted OK with a QC remark still have to go back and have that defect repaired.
   Which step repairs which defect is a rule (web/defect_categories.json -> repairGroups), because the database
   does not link a repair job to the remark it fixes: learning it from "the next repair job of the lot" copied
   dispatcher habits (e.g. sending stone defects to laser first) instead of the repair itself.
   Result sets:
     1 repair_emp - JobNum x kind (charged = ซ่อมคิดบัญชี, free = ซ่อมไม่คิดบัญชี) x EmpCode, last 365 days */
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

SELECT h.JobNum, h.JobType, CASE WHEN h.ChkAccount = 1 THEN 'charged' ELSE 'free' END AS kind, h.EmpCode,
       COUNT(*) AS jobs, SUM(d.TtQty) AS qty, CONVERT(varchar(10), MAX(h.JobDate), 120) AS last_job
FROM JobHead h JOIN JobDetail d ON d.DocNo = h.DocNo AND d.EmpCode = h.EmpCode
WHERE h.JobDate >= DATEADD(day, -365, GETDATE()) AND h.BillCancel = 0
  AND (h.ChkAccount = 1 OR h.ChkAccountNot = 1) AND d.TtQty > 0
GROUP BY h.JobNum, h.JobType, CASE WHEN h.ChkAccount = 1 THEN 'charged' ELSE 'free' END, h.EmpCode;
