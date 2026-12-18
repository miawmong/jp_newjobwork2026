/*
  DRAFT - NOT RUN.  Needs the user's explicit approval before execution (ALTER TABLE rule).
  0001_add_SourceApp.sql

  Purpose : add the provenance column  SourceApp varchar(10) NULL  ("which program created/changed this row",
            value 'NJ' for the intelligent dispatch system) to the 12 ERP tables that NJ writes or that are
            UNION-ed with them by the FoxPro programs (decided by the user 2026-12-18).
  Target  : SQL Server 2008 R2.  Test database ONLY:  PrincessDataSQL2008.
  Behavior: * adds a NULLable column with NO default and NO back-fill -> metadata-only change, existing rows stay NULL
              (existing rows were not written by NJ, so NULL is the correct value)
            * re-runnable: skips a table that already has the column
            * each table is altered separately; a lock wait longer than 10 s makes that table fail (message printed)
              instead of blocking users - just run the script again later for the tables that failed
            * ALTER TABLE takes a short schema lock -> run when nobody is using JobWork/InputBill
            * refuses to run if the connected database is not the expected one
  After   : run 0001_add_SourceApp_verify.sql (read-only) to confirm all 12 tables.
  Rollback: 0001_add_SourceApp_rollback.sql (also needs approval).
*/

-- ---- safety guard: wrong database => nothing below is executed ------------------------------------------------
IF DB_NAME() <> N'PrincessDataSQL2008'
BEGIN
    RAISERROR(N'Wrong database. This draft is allowed on PrincessDataSQL2008 (Test) only. Nothing was executed.', 16, 1);
    SET NOEXEC ON;
END
GO

SET LOCK_TIMEOUT 10000;   -- ms; fail fast instead of waiting on a busy table
SET XACT_ABORT OFF;
GO

-- ---- the 9 main tables ------------------------------------------------------------------------------------------
-- 1/12
IF OBJECT_ID(N'dbo.JobHead', N'U') IS NULL
    RAISERROR(N'dbo.JobHead not found', 16, 1)
ELSE IF COL_LENGTH(N'dbo.JobHead', N'SourceApp') IS NOT NULL
    PRINT N'dbo.JobHead: SourceApp already exists - skipped'
ELSE
BEGIN
BEGIN TRY
    ALTER TABLE dbo.JobHead ADD SourceApp varchar(10) NULL;
    PRINT N'dbo.JobHead: SourceApp added';
END TRY
BEGIN CATCH
    PRINT N'dbo.JobHead: FAILED - ' + ERROR_MESSAGE();
END CATCH
END
GO
-- 2/12
IF OBJECT_ID(N'dbo.JobDetail', N'U') IS NULL
    RAISERROR(N'dbo.JobDetail not found', 16, 1)
ELSE IF COL_LENGTH(N'dbo.JobDetail', N'SourceApp') IS NOT NULL
    PRINT N'dbo.JobDetail: SourceApp already exists - skipped'
ELSE
BEGIN
BEGIN TRY
    ALTER TABLE dbo.JobDetail ADD SourceApp varchar(10) NULL;
    PRINT N'dbo.JobDetail: SourceApp added';
END TRY
BEGIN CATCH
    PRINT N'dbo.JobDetail: FAILED - ' + ERROR_MESSAGE();
END CATCH
END
GO
-- 3/12
IF OBJECT_ID(N'dbo.JobCost_DetailJob', N'U') IS NULL
    RAISERROR(N'dbo.JobCost_DetailJob not found', 16, 1)
ELSE IF COL_LENGTH(N'dbo.JobCost_DetailJob', N'SourceApp') IS NOT NULL
    PRINT N'dbo.JobCost_DetailJob: SourceApp already exists - skipped'
ELSE
BEGIN
BEGIN TRY
    ALTER TABLE dbo.JobCost_DetailJob ADD SourceApp varchar(10) NULL;
    PRINT N'dbo.JobCost_DetailJob: SourceApp added';
END TRY
BEGIN CATCH
    PRINT N'dbo.JobCost_DetailJob: FAILED - ' + ERROR_MESSAGE();
END CATCH
END
GO
-- 4/12
IF OBJECT_ID(N'dbo.JobGemEmp', N'U') IS NULL
    RAISERROR(N'dbo.JobGemEmp not found', 16, 1)
ELSE IF COL_LENGTH(N'dbo.JobGemEmp', N'SourceApp') IS NOT NULL
    PRINT N'dbo.JobGemEmp: SourceApp already exists - skipped'
ELSE
BEGIN
BEGIN TRY
    ALTER TABLE dbo.JobGemEmp ADD SourceApp varchar(10) NULL;
    PRINT N'dbo.JobGemEmp: SourceApp added';
END TRY
BEGIN CATCH
    PRINT N'dbo.JobGemEmp: FAILED - ' + ERROR_MESSAGE();
END CATCH
END
GO
-- 5/12
IF OBJECT_ID(N'dbo.JobGemDetail', N'U') IS NULL
    RAISERROR(N'dbo.JobGemDetail not found', 16, 1)
ELSE IF COL_LENGTH(N'dbo.JobGemDetail', N'SourceApp') IS NOT NULL
    PRINT N'dbo.JobGemDetail: SourceApp already exists - skipped'
ELSE
BEGIN
BEGIN TRY
    ALTER TABLE dbo.JobGemDetail ADD SourceApp varchar(10) NULL;
    PRINT N'dbo.JobGemDetail: SourceApp added';
END TRY
BEGIN CATCH
    PRINT N'dbo.JobGemDetail: FAILED - ' + ERROR_MESSAGE();
END CATCH
END
GO
-- 6/12
IF OBJECT_ID(N'dbo.JobModel', N'U') IS NULL
    RAISERROR(N'dbo.JobModel not found', 16, 1)
ELSE IF COL_LENGTH(N'dbo.JobModel', N'SourceApp') IS NOT NULL
    PRINT N'dbo.JobModel: SourceApp already exists - skipped'
ELSE
BEGIN
BEGIN TRY
    ALTER TABLE dbo.JobModel ADD SourceApp varchar(10) NULL;
    PRINT N'dbo.JobModel: SourceApp added';
END TRY
BEGIN CATCH
    PRINT N'dbo.JobModel: FAILED - ' + ERROR_MESSAGE();
END CATCH
END
GO
-- 7/12
IF OBJECT_ID(N'dbo.PSKTran2', N'U') IS NULL
    RAISERROR(N'dbo.PSKTran2 not found', 16, 1)
ELSE IF COL_LENGTH(N'dbo.PSKTran2', N'SourceApp') IS NOT NULL
    PRINT N'dbo.PSKTran2: SourceApp already exists - skipped'
ELSE
BEGIN
BEGIN TRY
    ALTER TABLE dbo.PSKTran2 ADD SourceApp varchar(10) NULL;
    PRINT N'dbo.PSKTran2: SourceApp added';
END TRY
BEGIN CATCH
    PRINT N'dbo.PSKTran2: FAILED - ' + ERROR_MESSAGE();
END CATCH
END
GO
-- 8/12
IF OBJECT_ID(N'dbo.Job_EmpDamage', N'U') IS NULL
    RAISERROR(N'dbo.Job_EmpDamage not found', 16, 1)
ELSE IF COL_LENGTH(N'dbo.Job_EmpDamage', N'SourceApp') IS NOT NULL
    PRINT N'dbo.Job_EmpDamage: SourceApp already exists - skipped'
ELSE
BEGIN
BEGIN TRY
    ALTER TABLE dbo.Job_EmpDamage ADD SourceApp varchar(10) NULL;
    PRINT N'dbo.Job_EmpDamage: SourceApp added';
END TRY
BEGIN CATCH
    PRINT N'dbo.Job_EmpDamage: FAILED - ' + ERROR_MESSAGE();
END CATCH
END
GO
-- 9/12
IF OBJECT_ID(N'dbo.JobDress_remnant', N'U') IS NULL
    RAISERROR(N'dbo.JobDress_remnant not found', 16, 1)
ELSE IF COL_LENGTH(N'dbo.JobDress_remnant', N'SourceApp') IS NOT NULL
    PRINT N'dbo.JobDress_remnant: SourceApp already exists - skipped'
ELSE
BEGIN
BEGIN TRY
    ALTER TABLE dbo.JobDress_remnant ADD SourceApp varchar(10) NULL;
    PRINT N'dbo.JobDress_remnant: SourceApp added';
END TRY
BEGIN CATCH
    PRINT N'dbo.JobDress_remnant: FAILED - ' + ERROR_MESSAGE();
END CATCH
END
GO

-- ---- the 3 tables that FoxPro UNIONs with the main tables (select * ... union all select * ...) -------------------
-- the new column is appended LAST in both tables of each pair, so the positional UNION keeps working.
-- 10/12  history of JobHead   (JobHead UNION ALL JobHeadH)
IF OBJECT_ID(N'dbo.JobHeadH', N'U') IS NULL
    RAISERROR(N'dbo.JobHeadH not found', 16, 1)
ELSE IF COL_LENGTH(N'dbo.JobHeadH', N'SourceApp') IS NOT NULL
    PRINT N'dbo.JobHeadH: SourceApp already exists - skipped'
ELSE
BEGIN
BEGIN TRY
    ALTER TABLE dbo.JobHeadH ADD SourceApp varchar(10) NULL;
    PRINT N'dbo.JobHeadH: SourceApp added';
END TRY
BEGIN CATCH
    PRINT N'dbo.JobHeadH: FAILED - ' + ERROR_MESSAGE();
END CATCH
END
GO
-- 11/12  history of JobDetail (JobDetail UNION ALL JobDetailH)
IF OBJECT_ID(N'dbo.JobDetailH', N'U') IS NULL
    RAISERROR(N'dbo.JobDetailH not found', 16, 1)
ELSE IF COL_LENGTH(N'dbo.JobDetailH', N'SourceApp') IS NOT NULL
    PRINT N'dbo.JobDetailH: SourceApp already exists - skipped'
ELSE
BEGIN
BEGIN TRY
    ALTER TABLE dbo.JobDetailH ADD SourceApp varchar(10) NULL;
    PRINT N'dbo.JobDetailH: SourceApp added';
END TRY
BEGIN CATCH
    PRINT N'dbo.JobDetailH: FAILED - ' + ERROR_MESSAGE();
END CATCH
END
GO
-- 12/12  (JobGemEmp UNION ALL JobGemEmp1)
IF OBJECT_ID(N'dbo.JobGemEmp1', N'U') IS NULL
    RAISERROR(N'dbo.JobGemEmp1 not found', 16, 1)
ELSE IF COL_LENGTH(N'dbo.JobGemEmp1', N'SourceApp') IS NOT NULL
    PRINT N'dbo.JobGemEmp1: SourceApp already exists - skipped'
ELSE
BEGIN
BEGIN TRY
    ALTER TABLE dbo.JobGemEmp1 ADD SourceApp varchar(10) NULL;
    PRINT N'dbo.JobGemEmp1: SourceApp added';
END TRY
BEGIN CATCH
    PRINT N'dbo.JobGemEmp1: FAILED - ' + ERROR_MESSAGE();
END CATCH
END
GO

SET LOCK_TIMEOUT -1;
SET NOEXEC OFF;
GO
