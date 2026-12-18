/* Dispatch Brain - which step each material is picked up for (READ-ONLY, user 2026-11-27 แผนกวัตถุดิบ)
   PSKStock's per-step flags (Foundry, Dress, ...) are never set, so the step comes from history: material issues
   (PSKTran2 Doc_Type ISS) against a job ticket, counted by the ticket's step (JobHead.JobType), last 365 days.
   Check 2026-11-27 (25,226 issue lines, 13 months): the most common step per code covers 93% of lines
   (ก้าน -> แต่ง 94%, แป้น -> ชุบ 87%, สร้อย / สปริง / ก้ามกุ้ง -> ตัวเรือนสำเร็จ 96-99.7%).
   Result sets:
     1 steps - code, product group, receiving step (JobType), lines */
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

SELECT LTRIM(RTRIM(t.Product_Code)) AS code, LTRIM(RTRIM(ISNULL(s.Product_Group, ''))) AS grp, h.JobType AS jt, COUNT(*) AS n
FROM PSKTran2 t
JOIN JobDetail d ON d.JobBarcode = t.Jobbarcode
JOIN JobHead h ON h.DocNo = d.DocNo AND h.EmpCode = d.EmpCode
LEFT JOIN PSKStock s ON s.Product_Code = t.Product_Code
WHERE t.Doc_Type = 'ISS' AND t.Date >= DATEADD(day, -365, GETDATE()) AND ISNULL(t.Jobbarcode, '') <> ''
GROUP BY LTRIM(RTRIM(t.Product_Code)), LTRIM(RTRIM(ISNULL(s.Product_Group, ''))), h.JobType;
