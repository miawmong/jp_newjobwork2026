/*
  DRAFT - NOT RUN.  Needs the user's explicit approval (ALTER TABLE ... DROP COLUMN).
  Undoes 0001_add_SourceApp.sql.  WARNING: dropping the column permanently deletes whatever NJ has written into it
  ('NJ' markers).  Do not run on a table once other code depends on the column.
  Test database ONLY:  PrincessDataSQL2008.
*/
IF DB_NAME() <> N'PrincessDataSQL2008'
BEGIN
    RAISERROR(N'Wrong database. Nothing was executed.', 16, 1);
    SET NOEXEC ON;
END
GO
SET LOCK_TIMEOUT 10000;
GO

DECLARE @t TABLE (n sysname);
INSERT INTO @t (n)
SELECT 'JobHead' UNION ALL SELECT 'JobDetail' UNION ALL SELECT 'JobCost_DetailJob' UNION ALL SELECT 'JobGemEmp'
UNION ALL SELECT 'JobGemDetail' UNION ALL SELECT 'JobModel' UNION ALL SELECT 'PSKTran2' UNION ALL SELECT 'Job_EmpDamage'
UNION ALL SELECT 'JobDress_remnant' UNION ALL SELECT 'JobHeadH' UNION ALL SELECT 'JobDetailH' UNION ALL SELECT 'JobGemEmp1';

DECLARE @n sysname, @sql nvarchar(400);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT n FROM @t;
OPEN c;
FETCH NEXT FROM c INTO @n;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF OBJECT_ID(N'dbo.' + @n, N'U') IS NOT NULL AND COL_LENGTH(N'dbo.' + @n, N'SourceApp') IS NOT NULL
    BEGIN
        SET @sql = N'ALTER TABLE dbo.' + QUOTENAME(@n) + N' DROP COLUMN SourceApp;';
        BEGIN TRY
            EXEC (@sql);
            PRINT N'dbo.' + @n + N': SourceApp dropped';
        END TRY
        BEGIN CATCH
            PRINT N'dbo.' + @n + N': FAILED - ' + ERROR_MESSAGE();
        END CATCH
    END
    ELSE PRINT N'dbo.' + @n + N': no SourceApp column - skipped';
    FETCH NEXT FROM c INTO @n;
END
CLOSE c;
DEALLOCATE c;
GO
SET LOCK_TIMEOUT -1;
SET NOEXEC OFF;
GO
