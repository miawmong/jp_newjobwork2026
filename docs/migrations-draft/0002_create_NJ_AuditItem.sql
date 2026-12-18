/*
  0002_create_NJ_AuditItem.sql
  Purpose : create the 3 NJ tables that hold "items waiting for Audit" (ช่างต้องขยายคุณสมบัติ / งบเต็ม -> ซ่อมคิดบัญชี).
            Design source: docs/spac_NJ.md, section "ร่างตาราง 'รายการรอ Audit'".  User approved creation on Test 2026-12-18.
  Target  : SQL Server 2008 R2, Test database ONLY: PrincessDataSQL2008.
  Behavior: re-runnable (a table that already exists is skipped), refuses to run on any other database.
            Creates NEW tables only - no ERP table is touched.  Column types mirror the ERP columns they copy
            (JobDetail.DocNo varchar(12), LotNo varchar(10), TtQty decimal(10,1), Ttlwg/PriceJob decimal(18,2), ...).
            Free text is nvarchar (Thai).  Times default to GETDATE() = server time.
  Rollback: 0002_create_NJ_AuditItem_rollback.sql (needs approval).
*/
IF DB_NAME() <> N'PrincessDataSQL2008'
BEGIN
    RAISERROR(N'Wrong database. This draft is allowed on PrincessDataSQL2008 (Test) only. Nothing was executed.', 16, 1);
    SET NOEXEC ON;
END
GO

-- 1/3 one row per item waiting for Audit
IF OBJECT_ID(N'dbo.NJ_AuditItem', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.NJ_AuditItem
    (
        ItemId        int IDENTITY(1,1) NOT NULL,
        ItemType      varchar(20)   NOT NULL,   -- SILVER_EXTEND | BUDGET_FULL_REPAIR (more types may come, so no CHECK)
        Status        tinyint       NOT NULL CONSTRAINT DF_NJ_AuditItem_Status DEFAULT (0),  -- 0 waiting, 1 approved, 2 rejected, 3 cancelled
        DocNo         varchar(12)   NOT NULL,   -- JobHead/JobDetail.DocNo
        JobBarcode    varchar(12)   NOT NULL,   -- JobDetail.JobBarcode
        LotNo         varchar(10)   NOT NULL,
        JobType       int           NOT NULL,
        JobNum        int           NOT NULL,
        OrderNo       varchar(8)    NOT NULL,
        EmpCode       int           NOT NULL,   -- craftsman chosen by NJ (code only, no name)
        BillKind      varchar(16)   NOT NULL,   -- new | repair_charged
        Qty           decimal(10,1) NOT NULL,   -- copy of JobDetail.TtQty at bill time
        Ttlwg         decimal(18,2) NOT NULL,
        PriceJob      decimal(18,2) NOT NULL,
        WageAmount    decimal(18,2) NOT NULL,   -- PriceJob * Qty, compared with the damage deduction of a repair bill
        SilverStatus  varchar(12)   NULL,       -- over | extend | extend_risk (SILVER_EXTEND only)
        Issues        nvarchar(500) NULL,
        PrintNo       int           NOT NULL CONSTRAINT DF_NJ_AuditItem_PrintNo DEFAULT (0),
        CreatedBy     varchar(50)   NOT NULL,
        CreatedAt     datetime      NOT NULL CONSTRAINT DF_NJ_AuditItem_CreatedAt DEFAULT (GETDATE()),
        DecidedBy     varchar(50)   NULL,
        DecidedAt     datetime      NULL,
        DecisionNote  nvarchar(150) NULL,
        SourceApp     varchar(10)   NOT NULL,   -- 'NJ'
        CONSTRAINT PK_NJ_AuditItem PRIMARY KEY CLUSTERED (ItemId),
        CONSTRAINT CK_NJ_AuditItem_Status CHECK (Status BETWEEN 0 AND 3)
    );
    CREATE NONCLUSTERED INDEX IX_NJ_AuditItem_LotJobType ON dbo.NJ_AuditItem (LotNo, JobType, ItemType, Status);   -- duplicate-block rule
    CREATE NONCLUSTERED INDEX IX_NJ_AuditItem_StatusCreated ON dbo.NJ_AuditItem (Status, CreatedAt);               -- waiting list screen
    PRINT N'dbo.NJ_AuditItem created';
END
ELSE PRINT N'dbo.NJ_AuditItem already exists - skipped';
GO

-- 2/3 craftsmen Audit considers / chooses to deduct (BUDGET_FULL_REPAIR only; several per item)
IF OBJECT_ID(N'dbo.NJ_AuditItemFault', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.NJ_AuditItemFault
    (
        ItemId       int           NOT NULL,
        Seq          int           NOT NULL,
        EmpCode      int           NOT NULL,
        Origin       varchar(16)   NOT NULL,   -- WORKED_ON_LOT (earlier craftsman of this Lot) | NEXT_RANKED (next one NJ ranked)
        Step         varchar(12)   NOT NULL,   -- SUGGESTED (listed by NJ) | CHOSEN (Audit picked for the deduction)
        DeductQty    int           NULL,       -- mirrors Job_EmpDamage.Qty
        DeductPrice  decimal(10,2) NULL,       -- mirrors Job_EmpDamage.Price
        Note         nvarchar(200) NULL,
        CreatedBy    varchar(50)   NOT NULL,
        CreatedAt    datetime      NOT NULL CONSTRAINT DF_NJ_AuditItemFault_CreatedAt DEFAULT (GETDATE()),
        SourceApp    varchar(10)   NOT NULL,
        CONSTRAINT PK_NJ_AuditItemFault PRIMARY KEY CLUSTERED (ItemId, Seq),
        CONSTRAINT FK_NJ_AuditItemFault_Item FOREIGN KEY (ItemId) REFERENCES dbo.NJ_AuditItem (ItemId)
    );
    PRINT N'dbo.NJ_AuditItemFault created';
END
ELSE PRINT N'dbo.NJ_AuditItemFault already exists - skipped';
GO

-- 3/3 what happened to the item and when (opened, printed, approved, rejected, cancelled, fault_chosen ...)
IF OBJECT_ID(N'dbo.NJ_AuditItemHistory', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.NJ_AuditItemHistory
    (
        HistId     int IDENTITY(1,1) NOT NULL,
        ItemId     int           NOT NULL,
        EventAt    datetime      NOT NULL CONSTRAINT DF_NJ_AuditItemHistory_EventAt DEFAULT (GETDATE()),
        ByUser     varchar(50)   NOT NULL,
        What       varchar(30)   NOT NULL,
        Detail     nvarchar(500) NULL,
        SourceApp  varchar(10)   NOT NULL,
        CONSTRAINT PK_NJ_AuditItemHistory PRIMARY KEY CLUSTERED (HistId),
        CONSTRAINT FK_NJ_AuditItemHistory_Item FOREIGN KEY (ItemId) REFERENCES dbo.NJ_AuditItem (ItemId)
    );
    CREATE NONCLUSTERED INDEX IX_NJ_AuditItemHistory_Item ON dbo.NJ_AuditItemHistory (ItemId, EventAt);
    PRINT N'dbo.NJ_AuditItemHistory created';
END
ELSE PRINT N'dbo.NJ_AuditItemHistory already exists - skipped';
GO

SET NOEXEC OFF;
GO
