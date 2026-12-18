/*
  DRAFT - NOT RUN.  Needs the user's explicit approval (DROP TABLE).
  Undoes 0002_create_NJ_AuditItem.sql.  WARNING: permanently deletes the 3 tables AND every row in them.
  Only NJ_ tables are dropped; no ERP table is touched.  Test database ONLY: PrincessDataSQL2008.
*/
IF DB_NAME() <> N'PrincessDataSQL2008'
BEGIN
    RAISERROR(N'Wrong database. Nothing was executed.', 16, 1);
    SET NOEXEC ON;
END
GO
IF OBJECT_ID(N'dbo.NJ_AuditItemHistory', N'U') IS NOT NULL DROP TABLE dbo.NJ_AuditItemHistory;   -- children first
IF OBJECT_ID(N'dbo.NJ_AuditItemFault',   N'U') IS NOT NULL DROP TABLE dbo.NJ_AuditItemFault;
IF OBJECT_ID(N'dbo.NJ_AuditItem',        N'U') IS NOT NULL DROP TABLE dbo.NJ_AuditItem;
GO
SET NOEXEC OFF;
GO
