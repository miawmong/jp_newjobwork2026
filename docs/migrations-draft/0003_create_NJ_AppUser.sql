/*
  0003_create_NJ_AppUser.sql        *** DRAFT - NOT RUN - waiting for the user to read and approve ***
  Purpose : the single login for all 3 systems (NJ / JW / IB): users, their roles per system, and a security log.
            Design source: docs/spac_NJ.md, section "ร่างตาราง NJ_AppUser".
  Target  : SQL Server 2008 R2, Test database ONLY: PrincessDataSQL2008 (collation Thai_CI_AS).
  Behavior: re-runnable (existing table is skipped), refuses to run on any other database.
            Creates NEW tables only - no ERP table is touched.  Inserts NO rows (no users, no passwords, no hashes).
            The first admin account is created by the application, not by this script.
  Rollback: 0003_create_NJ_AppUser_rollback.sql (needs approval).
*/
IF DB_NAME() <> N'PrincessDataSQL2008'
BEGIN
    RAISERROR(N'Wrong database. This draft is allowed on PrincessDataSQL2008 (Test) only. Nothing was executed.', 16, 1);
    SET NOEXEC ON;
END
GO

-- 1/3 one row per person who can log in
IF OBJECT_ID(N'dbo.NJ_AppUser', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.NJ_AppUser
    (
        UserId             int IDENTITY(1,1) NOT NULL,
        UserCode           varchar(20)   NOT NULL,   -- login code (the old "code" field, e.g. a staff code)
        DisplayName        nvarchar(100) NOT NULL,
        Team               nvarchar(50)  NULL,
        PasswordHash       varchar(255)  NOT NULL,   -- salted hash made by the application (PBKDF2 via ASP.NET Identity hasher); never a plain password, never the old SHA-256 PIN hash
        MustChangePassword bit           NOT NULL CONSTRAINT DF_NJ_AppUser_MustChange DEFAULT (1),
        IsActive           bit           NOT NULL CONSTRAINT DF_NJ_AppUser_IsActive DEFAULT (1),
        LastLoginAt        datetime      NULL,
        PasswordChangedAt  datetime      NULL,
        CreatedAt          datetime      NOT NULL CONSTRAINT DF_NJ_AppUser_CreatedAt DEFAULT (GETDATE()),
        CreatedBy          varchar(50)   NOT NULL,
        UpdatedAt          datetime      NULL,
        UpdatedBy          varchar(50)   NULL,
        SourceApp          varchar(10)   NOT NULL,   -- 'NJ'
        CONSTRAINT PK_NJ_AppUser PRIMARY KEY CLUSTERED (UserId)
    );
    CREATE UNIQUE NONCLUSTERED INDEX UX_NJ_AppUser_UserCode ON dbo.NJ_AppUser (UserCode);
    PRINT N'dbo.NJ_AppUser created';
END
ELSE PRINT N'dbo.NJ_AppUser already exists - skipped';
GO

-- 2/3 which role a user has in which system (one login, rights per system)
IF OBJECT_ID(N'dbo.NJ_AppUserRole', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.NJ_AppUserRole
    (
        UserId     int         NOT NULL,
        App        varchar(10) NOT NULL,   -- NJ | JW | IB  (same codes as SourceApp)
        Role       varchar(30) NOT NULL,   -- NJ: dispatcher, auditor, qclead, gem, mat, center, admin.  JW / IB roles are not defined yet (no CHECK on purpose)
        CreatedAt  datetime    NOT NULL CONSTRAINT DF_NJ_AppUserRole_CreatedAt DEFAULT (GETDATE()),
        CreatedBy  varchar(50) NOT NULL,
        SourceApp  varchar(10) NOT NULL,
        CONSTRAINT PK_NJ_AppUserRole PRIMARY KEY CLUSTERED (UserId, App, Role),
        CONSTRAINT FK_NJ_AppUserRole_User FOREIGN KEY (UserId) REFERENCES dbo.NJ_AppUser (UserId),
        CONSTRAINT CK_NJ_AppUserRole_App CHECK (App IN ('NJ', 'JW', 'IB'))
    );
    PRINT N'dbo.NJ_AppUserRole created';
END
ELSE PRINT N'dbo.NJ_AppUserRole already exists - skipped';
GO

-- 3/3 security log (login ok/failed, password reset, role change, ...). UserId is NULL when the code typed does not exist.
-- User decision 2026-12-18: NO automatic lockout (so no lock columns). Failed logins are still logged here.
IF OBJECT_ID(N'dbo.NJ_AppUserLog', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.NJ_AppUserLog
    (
        LogId         int IDENTITY(1,1) NOT NULL,
        UserId        int           NULL,
        UserCodeTried varchar(20)   NULL,     -- the code typed at login (for failed attempts on unknown codes)
        EventAt       datetime      NOT NULL CONSTRAINT DF_NJ_AppUserLog_EventAt DEFAULT (GETDATE()),
        ByUser        varchar(50)   NULL,     -- who did it (admin for role/reset changes); NULL for self login
        What          varchar(30)   NOT NULL, -- created | login_ok | login_failed | password_changed | password_reset | role_added | role_removed | deactivated | activated
        Detail        nvarchar(500) NULL,     -- never put a password or hash here
        IpAddress     varchar(45)   NULL,
        SourceApp     varchar(10)   NOT NULL,
        CONSTRAINT PK_NJ_AppUserLog PRIMARY KEY CLUSTERED (LogId),
        CONSTRAINT FK_NJ_AppUserLog_User FOREIGN KEY (UserId) REFERENCES dbo.NJ_AppUser (UserId)
    );
    CREATE NONCLUSTERED INDEX IX_NJ_AppUserLog_UserEvent ON dbo.NJ_AppUserLog (UserId, EventAt);
    PRINT N'dbo.NJ_AppUserLog created';
END
ELSE PRINT N'dbo.NJ_AppUserLog already exists - skipped';
GO

SET NOEXEC OFF;
GO
