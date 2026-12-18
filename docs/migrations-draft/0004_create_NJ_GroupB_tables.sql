/*
  0004_create_NJ_GroupB_tables.sql   *** DRAFT - NOT RUN. Needs user approval before CREATE TABLE (Test DB only). ***
  Purpose : tables for the JSON data of the old Dispatch Brain / Control Tower (spac_NJ.md "JSON -> Table", group B).
            Rows, not blobs (rule). EmpCode only, no craftsman names. Every table has SourceApp + who/when.
  Design source (read-only, 2026-12-18): real sample files on this machine
            %LOCALAPPDATA%\ControlTower\bom\*\v1.json (3,181 files, all v1), ...\agent\<date>.json (6 files),
            %LOCALAPPDATA%\DispatchBrain\sandbox\gem_prep.json / mat_prep.json (2 demo cards each).
  NOT covered (no sample file found, so fields would be guesses): settings, qc_assign, step_teach, plans(+log), agent marks.
  Notes   : PrepCard line fields come from web/prep.js (sample cards have empty "lines"), not from a sample file.
            BOM "remark.specs" repeats step specs, so only the route text is kept. Agent "snap" (yesterday's per-order state
            used to detect new signals) is NOT in this draft - to be decided together with the agent service.
  Target  : SQL Server 2008 R2, PrincessDataSQL2008 only.  Re-runnable.  Seed scripts are separate (not in this file).
*/
IF DB_NAME() <> N'PrincessDataSQL2008'
BEGIN
    RAISERROR(N'Wrong database. Test only (PrincessDataSQL2008). Nothing was executed.', 16, 1);
    SET NOEXEC ON;
END
GO

/* ---------- A. gem / material preparation cards (prep.js) ---------- */
IF OBJECT_ID(N'dbo.NJ_PrepCard', N'U') IS NULL
CREATE TABLE dbo.NJ_PrepCard
(
    CardId        int IDENTITY(1,1) NOT NULL,
    Kind          varchar(3)    NOT NULL,   -- gem | mat
    CardKey       varchar(60)   NOT NULL,   -- original key, e.g. READY|<JobBarcode>|<JobNum>|
    LotNo         varchar(10)   NOT NULL,
    OrderNo       varchar(8)    NOT NULL,
    Article       varchar(20)   NOT NULL,
    Qty           decimal(12,3) NOT NULL,   -- sample has 0.5 -> not int
    Status        varchar(12)   NOT NULL,   -- requested | started | ready (issued)
    RequestedBy   varchar(50)   NULL, RequestedAt datetime NULL,
    StartedBy     varchar(50)   NULL, StartedAt   datetime NULL,
    IssuedBy      varchar(50)   NULL, IssuedAt    datetime NULL,
    Note          nvarchar(150) NULL,
    SourceApp     varchar(10)   NOT NULL,
    CreatedAt     datetime      NOT NULL CONSTRAINT DF_NJ_PrepCard_CreatedAt DEFAULT (GETDATE()),
    CONSTRAINT PK_NJ_PrepCard PRIMARY KEY CLUSTERED (CardId),
    CONSTRAINT UQ_NJ_PrepCard_Key UNIQUE (Kind, CardKey),
    CONSTRAINT CK_NJ_PrepCard_Kind CHECK (Kind IN ('gem','mat'))
);
GO
IF OBJECT_ID(N'dbo.NJ_PrepCardLine', N'U') IS NULL
CREATE TABLE dbo.NJ_PrepCardLine
(
    LineId        int IDENTITY(1,1) NOT NULL,
    CardId        int           NOT NULL,
    SeqNo         smallint      NOT NULL,
    Code          varchar(30)   NULL,
    Name          nvarchar(100) NULL,
    Size          nvarchar(30)  NULL,
    PerPiece      decimal(12,4) NULL,
    IssueQty      decimal(12,3) NULL,
    Unit          nvarchar(20)  NULL,
    IsManual      bit           NOT NULL CONSTRAINT DF_NJ_PrepCardLine_Manual DEFAULT (0),
    CONSTRAINT PK_NJ_PrepCardLine PRIMARY KEY CLUSTERED (LineId),
    CONSTRAINT FK_NJ_PrepCardLine_Card FOREIGN KEY (CardId) REFERENCES dbo.NJ_PrepCard (CardId)
);
GO
IF OBJECT_ID(N'dbo.NJ_PrepCardHistory', N'U') IS NULL
CREATE TABLE dbo.NJ_PrepCardHistory
(
    HistId        int IDENTITY(1,1) NOT NULL,
    CardId        int           NOT NULL,
    At            datetime      NOT NULL,
    ByUser        varchar(50)   NULL,
    What          varchar(20)   NOT NULL,   -- request | start | issue | reset
    CONSTRAINT PK_NJ_PrepCardHistory PRIMARY KEY CLUSTERED (HistId),
    CONSTRAINT FK_NJ_PrepCardHistory_Card FOREIGN KEY (CardId) REFERENCES dbo.NJ_PrepCard (CardId)
);
GO

/* ---------- B. BOM per article, one row set per version (bom.js) ---------- */
IF OBJECT_ID(N'dbo.NJ_BomVersion', N'U') IS NULL
CREATE TABLE dbo.NJ_BomVersion
(
    BomId         int IDENTITY(1,1) NOT NULL,
    Article       varchar(20)   NOT NULL,   -- longest in sample: 14
    Version       int           NOT NULL,
    ApprovedAt    datetime      NOT NULL,
    ApprovedBy    nvarchar(100) NOT NULL,   -- 'ระบบ (อนุมัติอัตโนมัติ)' or a person
    ApprovedByCode varchar(20)  NOT NULL,   -- 'auto' or user code
    Note          nvarchar(300) NULL,
    Route         nvarchar(100) NULL,       -- remark.route e.g. ห+ต+ร่อน+ฝ+...
    PlanLotNo     varchar(10)   NULL,       -- source.planLot
    SourceApp     varchar(10)   NOT NULL,
    CONSTRAINT PK_NJ_BomVersion PRIMARY KEY CLUSTERED (BomId),
    CONSTRAINT UQ_NJ_BomVersion UNIQUE (Article, Version)
);
GO
IF OBJECT_ID(N'dbo.NJ_BomStep', N'U') IS NULL
CREATE TABLE dbo.NJ_BomStep
(
    StepId        int IDENTITY(1,1) NOT NULL,
    BomId         int           NOT NULL,
    SeqNo         tinyint       NOT NULL,   -- order in the route (max 9 in sample)
    StepGroups    varchar(20)   NOT NULL,   -- "g": e.g. C / D / F (list joined by ',')
    Label         nvarchar(50)  NOT NULL,
    Days          int           NOT NULL,
    Sources       varchar(30)   NULL,       -- "src": plan,hist joined by ','
    CONSTRAINT PK_NJ_BomStep PRIMARY KEY CLUSTERED (StepId),
    CONSTRAINT FK_NJ_BomStep_Bom FOREIGN KEY (BomId) REFERENCES dbo.NJ_BomVersion (BomId)
);
IF OBJECT_ID(N'dbo.NJ_BomStepCode', N'U') IS NULL
CREATE TABLE dbo.NJ_BomStepCode
(
    Id            int IDENTITY(1,1) NOT NULL,
    StepId        int           NOT NULL,
    Code          varchar(20)   NOT NULL,   -- labour code (JobCode)
    Name          nvarchar(100) NULL,
    Price         decimal(18,2) NULL,
    RateSrc       varchar(20)   NULL,
    SamplePrice   decimal(18,2) NULL,
    CONSTRAINT PK_NJ_BomStepCode PRIMARY KEY CLUSTERED (Id),
    CONSTRAINT FK_NJ_BomStepCode_Step FOREIGN KEY (StepId) REFERENCES dbo.NJ_BomStep (StepId)
);
IF OBJECT_ID(N'dbo.NJ_BomStepSpec', N'U') IS NULL
CREATE TABLE dbo.NJ_BomStepSpec
(
    Id            int IDENTITY(1,1) NOT NULL,
    StepId        int           NOT NULL,
    What          nvarchar(60)  NOT NULL,   -- e.g. พิมพ์ / แต่ง
    LoValue       decimal(12,4) NULL,
    HiValue       decimal(12,4) NULL,       -- NULL when open-ended
    Per           nvarchar(20)  NULL,       -- คู่ / ...
    CONSTRAINT PK_NJ_BomStepSpec PRIMARY KEY CLUSTERED (Id),
    CONSTRAINT FK_NJ_BomStepSpec_Step FOREIGN KEY (StepId) REFERENCES dbo.NJ_BomStep (StepId)
);
IF OBJECT_ID(N'dbo.NJ_BomGem', N'U') IS NULL
CREATE TABLE dbo.NJ_BomGem
(
    Id            int IDENTITY(1,1) NOT NULL,
    BomId         int           NOT NULL,
    Color         varchar(20)   NULL,
    Shape         varchar(20)   NULL,
    Bottom        varchar(10)   NULL,
    Size          varchar(20)   NULL,
    Qty           decimal(12,3) NULL,
    How           nvarchar(60)  NULL,       -- setting type
    StepGroup     varchar(5)    NULL,
    CONSTRAINT PK_NJ_BomGem PRIMARY KEY CLUSTERED (Id),
    CONSTRAINT FK_NJ_BomGem_Bom FOREIGN KEY (BomId) REFERENCES dbo.NJ_BomVersion (BomId)
);
IF OBJECT_ID(N'dbo.NJ_BomMat', N'U') IS NULL
CREATE TABLE dbo.NJ_BomMat
(
    Id            int IDENTITY(1,1) NOT NULL,
    BomId         int           NOT NULL,
    MatCode       varchar(40)   NULL,       -- "id"
    Detail        nvarchar(200) NULL,
    Qty           decimal(12,3) NULL,
    Wg            decimal(12,4) NULL,
    Unit          nvarchar(20)  NULL,
    StepGroup     varchar(5)    NULL,
    CONSTRAINT PK_NJ_BomMat PRIMARY KEY CLUSTERED (Id),
    CONSTRAINT FK_NJ_BomMat_Bom FOREIGN KEY (BomId) REFERENCES dbo.NJ_BomVersion (BomId)
);
IF OBJECT_ID(N'dbo.NJ_BomHistLot', N'U') IS NULL
CREATE TABLE dbo.NJ_BomHistLot   -- source.histLots
(
    Id int IDENTITY(1,1) NOT NULL, BomId int NOT NULL, LotNo varchar(10) NOT NULL,
    CONSTRAINT PK_NJ_BomHistLot PRIMARY KEY CLUSTERED (Id),
    CONSTRAINT FK_NJ_BomHistLot_Bom FOREIGN KEY (BomId) REFERENCES dbo.NJ_BomVersion (BomId)
);
IF OBJECT_ID(N'dbo.NJ_BomPlating', N'U') IS NULL
CREATE TABLE dbo.NJ_BomPlating
(
    Id            int IDENTITY(1,1) NOT NULL,
    BomId         int           NOT NULL,
    Finish        nvarchar(100) NULL,
    PlatingText   nvarchar(200) NULL,
    Shades        nvarchar(100) NULL,       -- list joined by ',' (empty in most files)
    Lots          int           NULL,
    CONSTRAINT PK_NJ_BomPlating PRIMARY KEY CLUSTERED (Id),
    CONSTRAINT FK_NJ_BomPlating_Bom FOREIGN KEY (BomId) REFERENCES dbo.NJ_BomVersion (BomId)
);
IF OBJECT_ID(N'dbo.NJ_BomPlatingCode', N'U') IS NULL
CREATE TABLE dbo.NJ_BomPlatingCode
(
    Id int IDENTITY(1,1) NOT NULL, PlatingId int NOT NULL, Code varchar(20) NOT NULL, Name nvarchar(100) NULL, Price decimal(18,2) NULL,
    CONSTRAINT PK_NJ_BomPlatingCode PRIMARY KEY CLUSTERED (Id),
    CONSTRAINT FK_NJ_BomPlatingCode_Pl FOREIGN KEY (PlatingId) REFERENCES dbo.NJ_BomPlating (Id)
);
GO

/* ---------- C. daily agent report "งานวันนี้" (agent.js) ---------- */
IF OBJECT_ID(N'dbo.NJ_AgentRun', N'U') IS NULL
CREATE TABLE dbo.NJ_AgentRun
(
    RunId         int IDENTITY(1,1) NOT NULL,
    ReportDate    date          NOT NULL,   -- NOTE: SQL 2008 has date type
    CreatedAt     datetime      NOT NULL,
    BoardAt       datetime      NULL,       -- Control Tower data time
    PrevDate      date          NULL,
    CountA int NOT NULL, CountB int NOT NULL, CountC int NOT NULL, CountD int NOT NULL,
    PrevCountA int NULL, PrevCountB int NULL, PrevCountC int NULL, PrevCountD int NULL,
    SourceApp     varchar(10)   NOT NULL,
    CONSTRAINT PK_NJ_AgentRun PRIMARY KEY CLUSTERED (RunId),
    CONSTRAINT UQ_NJ_AgentRun_Date UNIQUE (ReportDate)
);
IF OBJECT_ID(N'dbo.NJ_AgentOrder', N'U') IS NULL
CREATE TABLE dbo.NJ_AgentOrder    -- "orders" + "b" merged (b = group B proposals)
(
    Id int IDENTITY(1,1) NOT NULL, RunId int NOT NULL,
    OrderNo varchar(10) NOT NULL, CustCode varchar(10) NULL, Kind varchar(10) NULL,   -- order | sample | test
    GrpCode char(1) NOT NULL, Band varchar(10) NULL, Slack int NULL, PLate int NULL,
    FinLo date NULL, FinHi date NULL, DueDate date NULL,
    ProposeDate date NULL, IsSample bit NULL, IsOld bit NULL,        -- only for group B
    Signals nvarchar(300) NULL,                                       -- list joined by ' | '
    CONSTRAINT PK_NJ_AgentOrder PRIMARY KEY CLUSTERED (Id),
    CONSTRAINT FK_NJ_AgentOrder_Run FOREIGN KEY (RunId) REFERENCES dbo.NJ_AgentRun (RunId)
);
IF OBJECT_ID(N'dbo.NJ_AgentItem', N'U') IS NULL
CREATE TABLE dbo.NJ_AgentItem
(
    Id int IDENTITY(1,1) NOT NULL, RunId int NOT NULL,
    ItemKey varchar(60) NOT NULL,        -- "id" e.g. <order>|<lot>|<kind>
    Kind varchar(20) NOT NULL, OwnerRole varchar(20) NOT NULL, OrderNo varchar(10) NULL, CustCode varchar(10) NULL,
    LotNo varchar(10) NULL, ListNo varchar(10) NULL, Article varchar(20) NULL, Code varchar(30) NULL,
    Qty decimal(12,3) NULL, Days int NULL, TextTh nvarchar(300) NULL, HowTh nvarchar(300) NULL,
    GrpCode char(1) NULL, Since date NULL, AgeDays int NULL,
    CONSTRAINT PK_NJ_AgentItem PRIMARY KEY CLUSTERED (Id),
    CONSTRAINT FK_NJ_AgentItem_Run FOREIGN KEY (RunId) REFERENCES dbo.NJ_AgentRun (RunId)
);
IF OBJECT_ID(N'dbo.NJ_AgentFollowup', N'U') IS NULL
CREATE TABLE dbo.NJ_AgentFollowup
(
    Id int IDENTITY(1,1) NOT NULL, RunId int NOT NULL,
    ItemKey varchar(60) NOT NULL, OrderNo varchar(10) NULL, OwnerRole varchar(20) NULL, TextTh nvarchar(300) NULL,
    Result varchar(10) NOT NULL,         -- done | gone
    Detail nvarchar(200) NULL,
    CONSTRAINT PK_NJ_AgentFollowup PRIMARY KEY CLUSTERED (Id),
    CONSTRAINT FK_NJ_AgentFollowup_Run FOREIGN KEY (RunId) REFERENCES dbo.NJ_AgentRun (RunId)
);
GO
