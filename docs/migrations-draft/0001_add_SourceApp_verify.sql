/*
  DRAFT. READ-ONLY (SELECT only) - safe to run any time, before or after 0001_add_SourceApp.sql.
  Shows, for the 12 tables, whether SourceApp exists, that it is the LAST column (needed for the FoxPro UNIONs),
  its type, and the column count of each UNION pair (must be equal).
*/
SELECT t.name                                         AS table_name,
       (SELECT COUNT(*) FROM sys.columns c WHERE c.object_id = t.object_id)                    AS column_count,
       sa.column_id                                   AS sourceapp_column_id,
       CASE WHEN sa.column_id IS NULL THEN 'MISSING'
            WHEN sa.column_id = (SELECT MAX(c2.column_id) FROM sys.columns c2 WHERE c2.object_id = t.object_id)
                 THEN 'ok (last column)' ELSE 'NOT LAST' END                                   AS position_check,
       TYPE_NAME(sa.user_type_id) + '(' + CAST(sa.max_length AS varchar(5)) + ')'               AS sourceapp_type,
       sa.is_nullable                                 AS sourceapp_nullable,
       (SELECT COUNT(*) FROM sys.default_constraints d WHERE d.parent_object_id = t.object_id
                                                         AND d.parent_column_id = sa.column_id) AS has_default
FROM sys.tables t
LEFT JOIN sys.columns sa ON sa.object_id = t.object_id AND sa.name = 'SourceApp'
WHERE t.name IN ('JobHead','JobDetail','JobCost_DetailJob','JobGemEmp','JobGemDetail','JobModel','PSKTran2',
                 'Job_EmpDamage','JobDress_remnant','JobHeadH','JobDetailH','JobGemEmp1')
ORDER BY t.name;

-- UNION pairs: column counts must match
SELECT p.base_table, p.pair_table,
       (SELECT COUNT(*) FROM sys.columns WHERE object_id = OBJECT_ID('dbo.' + p.base_table)) AS base_cols,
       (SELECT COUNT(*) FROM sys.columns WHERE object_id = OBJECT_ID('dbo.' + p.pair_table)) AS pair_cols
FROM (SELECT 'JobHead' AS base_table, 'JobHeadH' AS pair_table
      UNION ALL SELECT 'JobDetail', 'JobDetailH'
      UNION ALL SELECT 'JobGemEmp', 'JobGemEmp1') p;
