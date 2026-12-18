/*
  DRAFT - NOT RUN.  Needs the user's explicit approval (DROP TABLE).
  Undoes 0003_create_NJ_AppUser.sql.  WARNING: permanently deletes the 3 tables AND every row in them (users, roles, log).
  Only NJ_ tables are dropped; no ERP table is touched.  Test database ONLY: PrincessDataSQL2008.
*/
IF DB_NAME() <> N'PrincessDataSQL2008'
BEGIN
    RAISERROR(N'Wrong database. Nothing was executed.', 16, 1);
    SET NOEXEC ON;
END
GO
IF OBJECT_ID(N'dbo.NJ_AppUserLog',  N'U') IS NOT NULL DROP TABLE dbo.NJ_AppUserLog;    -- children first
IF OBJECT_ID(N'dbo.NJ_AppUserRole', N'U') IS NOT NULL DROP TABLE dbo.NJ_AppUserRole;
IF OBJECT_ID(N'dbo.NJ_AppUser',     N'U') IS NOT NULL DROP TABLE dbo.NJ_AppUser;
GO
SET NOEXEC OFF;
GO
