-- ============================================================
-- KHỞI TẠO CƠ SỞ DỮ LIỆU, BẢNG VÀ RÀNG BUỘC
-- ============================================================

-- SQL Server 2016 SP1 trở lên, khuyến nghị 2022. Chạy F5 trong SSMS, không cần chế độ SQLCMD.
-- Tạo bài học V2 riêng; không xóa database bài học cũ, không ghi vào TechMobile.
USE master;
GO

IF DB_ID(N'TechMobile_SQLStudy_v2') IS NOT NULL
BEGIN
    RAISERROR(N'Database bai hoc da ton tai. Dung, khong ghi de. Mo ket noi moi de query.', 16, 1);
    SET NOEXEC ON;

    -- Chặn các lô lệnh phía sau nếu SSMS tiếp tục gửi sau lỗi.
END;
GO

CREATE DATABASE TechMobile_SQLStudy_v2;
GO

USE TechMobile_SQLStudy_v2;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
GO

-- ============================================================
-- BẢNG: dbo.[User]
-- ============================================================

CREATE TABLE dbo.[User](
    UserId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY,
    FullName NVARCHAR(100) NULL,
    Role VARCHAR(8) NOT NULL CHECK(Role IN ('admin', 'staff', 'customer')),
    IsActive BIT NOT NULL DEFAULT 1,
    CHECK(UserId NOT LIKE '%[^0-9]%')
);

-- ============================================================
-- BẢNG: dbo.Brand
-- ============================================================

CREATE TABLE dbo.Brand(
    BrandName NVARCHAR(80) NOT NULL PRIMARY KEY
);

-- ============================================================
-- BẢNG: dbo.Category
-- ============================================================

CREATE TABLE dbo.Category(
    CategoryId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY,
    Name NVARCHAR(100) NOT NULL,
    CHECK(CategoryId NOT LIKE '%[^0-9]%')
);

-- ============================================================
-- BẢNG: dbo.Product
-- ============================================================

CREATE TABLE dbo.Product(
    ProductId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY,
    BrandName NVARCHAR(80) NOT NULL REFERENCES dbo.Brand(BrandName),
    CategoryId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL REFERENCES dbo.Category(CategoryId),
    Name NVARCHAR(150) NOT NULL,
    IsActive BIT NOT NULL DEFAULT 1,
    CHECK(ProductId NOT LIKE '%[^0-9]%'),
    UNIQUE(BrandName, Name)
);

-- ============================================================
-- BẢNG: dbo.Variant
-- ============================================================

CREATE TABLE dbo.Variant(
    ProductId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL REFERENCES dbo.Product(ProductId),
    VariantId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL,
    Color NVARCHAR(50) NOT NULL,
    RamGB SMALLINT NOT NULL CHECK(RamGB > 0),
    StorageGB INT NOT NULL CHECK(StorageGB > 0),
    SalePrice DECIMAL(18, 0) NOT NULL CHECK(SalePrice >= 0),
    WarrantyMonths SMALLINT NOT NULL DEFAULT 12 CHECK(WarrantyMonths BETWEEN 1 AND 60),
    IsActive BIT NOT NULL DEFAULT 1,
    PRIMARY KEY(ProductId, VariantId),
    CHECK(VariantId NOT LIKE '%[^0-9]%'),
    UNIQUE(ProductId, Color, RamGB, StorageGB)
);

-- ============================================================
-- BẢNG: dbo.Supplier
-- ============================================================

CREATE TABLE dbo.Supplier(
    SupplierId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY,
    Name NVARCHAR(150) NOT NULL,
    IsActive BIT NOT NULL DEFAULT 1,
    CHECK(SupplierId NOT LIKE '%[^0-9]%')
);

-- ============================================================
-- BẢNG: dbo.PurchaseReceipt
-- ============================================================

CREATE TABLE dbo.PurchaseReceipt(
    ReceiptId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY,
    SupplierId CHAR(13) COLLATE Latin1_General_100_BIN2 NULL REFERENCES dbo.Supplier(SupplierId),
    ReceivedAt DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
    ReceivedBy CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL REFERENCES dbo.[User](UserId),
    Note NVARCHAR(500) NULL,
    CHECK(ReceiptId NOT LIKE '%[^0-9]%')
);

-- ============================================================
-- BẢNG: dbo.ReceiptLine
--
-- Mỗi dòng nhập tương ứng một máy; SKU nằm ở Device, không lặp SKU trên dòng nhập.
-- ============================================================

CREATE TABLE dbo.ReceiptLine(
    ReceiptLineId UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    ReceiptId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL REFERENCES dbo.PurchaseReceipt(ReceiptId),
    UnitCostAtReceipt DECIMAL(18, 0) NULL CHECK(UnitCostAtReceipt >= 0)
);

-- ============================================================
-- BẢNG: dbo.Device
-- ============================================================

CREATE TABLE dbo.Device(
    DeviceId UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    ProductId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL,
    VariantId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL,
    ReceiptLineId UNIQUEIDENTIFIER NULL REFERENCES dbo.ReceiptLine(ReceiptLineId),
    IMEI VARCHAR(15) COLLATE Latin1_General_100_BIN2 NOT NULL UNIQUE,
    Status VARCHAR(16) NOT NULL DEFAULT 'available' CHECK(Status IN ('available', 'allocated', 'shipping', 'sold', 'return_pending', 'quarantine', 'retired')),
    ReceivedAt DATETIME2(3) NULL,
    PurchaseCost DECIMAL(18, 0) NULL CHECK(PurchaseCost >= 0),
    CostSource NVARCHAR(80) NULL,
    Origin VARCHAR(50) NOT NULL DEFAULT 'manual',
    HistoricalOnly BIT NOT NULL DEFAULT 0,
    FOREIGN KEY(ProductId, VariantId) REFERENCES dbo.Variant(ProductId, VariantId),
    CHECK(DATALENGTH(IMEI) = 15
        AND IMEI NOT LIKE '%[^0-9]%'),
    CHECK(HistoricalOnly = 0
        OR Status = 'retired')
);

CREATE UNIQUE INDEX UQ_Device_ReceiptLine
    ON dbo.Device(ReceiptLineId) WHERE ReceiptLineId IS NOT NULL;

-- ============================================================
-- BẢNG: dbo.SalesOrder
-- ============================================================

CREATE TABLE dbo.SalesOrder(
    OrderId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY,
    CustomerId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL REFERENCES dbo.[User](UserId),
    Status VARCHAR(12) NOT NULL DEFAULT 'pending' CHECK(Status IN ('pending', 'confirmed', 'shipping', 'delivered', 'completed', 'cancelled')),
    PaymentMethod VARCHAR(4) NOT NULL DEFAULT 'COD' CHECK(PaymentMethod IN ('COD', 'BANK')),
    PaymentStatus VARCHAR(6) NOT NULL DEFAULT 'unpaid' CHECK(PaymentStatus IN ('unpaid', 'paid')),
    DiscountAmount DECIMAL(18, 0) NULL CHECK(DiscountAmount >= 0),
    CreatedAt DATETIME2(3) NULL,
    ConfirmedAt DATETIME2(3) NULL,
    ShippedAt DATETIME2(3) NULL,
    DeliveredAt DATETIME2(3) NULL,
    CompletedAt DATETIME2(3) NULL,
    PaidAt DATETIME2(3) NULL,
    IsImported BIT NOT NULL DEFAULT 0,
    CHECK(OrderId NOT LIKE '%[^0-9]%'),

    -- Chỉ dữ liệu nguồn cũ được thiếu mốc; không lấy CreatedAt thay cho CompletedAt.
    CHECK(IsImported = 1
        OR (CreatedAt IS NOT NULL
            AND (Status NOT IN ('confirmed', 'shipping', 'delivered', 'completed')
                    OR ConfirmedAt IS NOT NULL)
            AND (Status NOT IN ('shipping', 'delivered', 'completed')
                    OR ShippedAt IS NOT NULL)
            AND (Status NOT IN ('delivered', 'completed')
                    OR DeliveredAt IS NOT NULL)
            AND (Status <> 'completed'
                    OR (CompletedAt IS NOT NULL
                        AND PaymentStatus = 'paid'))
            AND (PaymentStatus <> 'paid'
                    OR PaidAt IS NOT NULL))),
    CHECK(ConfirmedAt IS NULL
        OR CreatedAt IS NULL
        OR ConfirmedAt >= CreatedAt),
    CHECK(ShippedAt IS NULL
        OR ConfirmedAt IS NULL
        OR ShippedAt >= ConfirmedAt),
    CHECK(DeliveredAt IS NULL
        OR ShippedAt IS NULL
        OR DeliveredAt >= ShippedAt),
    CHECK(CompletedAt IS NULL
        OR DeliveredAt IS NULL
        OR CompletedAt >= DeliveredAt)
);

-- ============================================================
-- BẢNG: dbo.OrderLine
-- ============================================================

CREATE TABLE dbo.OrderLine(
    OrderLineId UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    OrderId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL REFERENCES dbo.SalesOrder(OrderId),
    ProductId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL,
    VariantId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL,
    Quantity INT NOT NULL CHECK(Quantity BETWEEN 1 AND 500),
    UnitPriceAtOrder DECIMAL(18, 0) NOT NULL CHECK(UnitPriceAtOrder >= 0),
    WarrantyMonthsAtOrder SMALLINT NULL CHECK(WarrantyMonthsAtOrder BETWEEN 1 AND 60),
    FOREIGN KEY(ProductId, VariantId) REFERENCES dbo.Variant(ProductId, VariantId),
    UNIQUE(OrderId, ProductId, VariantId)
);

-- ============================================================
-- BẢNG: dbo.DeviceAllocation
--
-- Bảo toàn mọi lần bán; chỉ yêu cầu DeviceId duy nhất trong các phân bổ hiện hành.
-- ============================================================

CREATE TABLE dbo.DeviceAllocation(
    AllocationId UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    OrderLineId UNIQUEIDENTIFIER NOT NULL REFERENCES dbo.OrderLine(OrderLineId),
    DeviceId UNIQUEIDENTIFIER NOT NULL REFERENCES dbo.Device(DeviceId),
    IsCurrent BIT NOT NULL DEFAULT 1,
    Evidence VARCHAR(24) NOT NULL DEFAULT 'assignment' CHECK(Evidence IN ('assignment', 'shipped_snapshot', 'historical_backfill')),
    AllocatedAt DATETIME2(3) NULL,
    CostSnapshot DECIMAL(18, 0) NULL CHECK(CostSnapshot >= 0),
    CostSnapshotSource NVARCHAR(80) NULL,
    UNIQUE(OrderLineId, DeviceId)
);

CREATE UNIQUE INDEX UQ_Allocation_CurrentDevice
    ON dbo.DeviceAllocation(DeviceId) WHERE IsCurrent = 1;

-- ============================================================
-- BẢNG: dbo.Warranty
-- ============================================================

CREATE TABLE dbo.Warranty(
    WarrantyId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY,
    AllocationId UNIQUEIDENTIFIER NOT NULL UNIQUE REFERENCES dbo.DeviceAllocation(AllocationId),
    StartedAt DATETIME2(3) NOT NULL,
    ExpiresAt DATETIME2(3) NOT NULL,
    Status VARCHAR(10) NOT NULL DEFAULT 'issued' CHECK(Status IN ('issued', 'suspended', 'void')),
    DateEstimated BIT NOT NULL DEFAULT 0,
    CHECK(WarrantyId NOT LIKE '%[^0-9]%'),
    CHECK(ExpiresAt > StartedAt)
);

-- ============================================================
-- BẢNG: dbo.WarrantyClaim
-- ============================================================

CREATE TABLE dbo.WarrantyClaim(
    ClaimId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY,
    WarrantyId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL REFERENCES dbo.Warranty(WarrantyId),
    Status VARCHAR(12) NOT NULL DEFAULT 'received' CHECK(Status IN ('received', 'inspecting', 'repairing', 'ready', 'returned', 'rejected')),
    ReportedIssue NVARCHAR(1000) NULL CHECK(LEN(LTRIM(RTRIM(ReportedIssue))) > 0),
    ReceivedAt DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
    ReceivedBy CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL REFERENCES dbo.[User](UserId),
    CHECK(ClaimId NOT LIKE '%[^0-9]%')
);

CREATE UNIQUE INDEX UQ_Claim_Open
    ON dbo.WarrantyClaim(WarrantyId) WHERE Status <> 'returned'
                                        AND Status <> 'rejected';

-- ============================================================
-- BẢNG: dbo.WarrantyClaimHistory
-- ============================================================

CREATE TABLE dbo.WarrantyClaimHistory(
    HistoryId UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    ClaimId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL REFERENCES dbo.WarrantyClaim(ClaimId),
    StepNumber INT NOT NULL CHECK(StepNumber > 0),
    Status VARCHAR(12) NOT NULL CHECK(Status IN ('received', 'inspecting', 'repairing', 'ready', 'returned', 'rejected')),
    OccurredAt DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
    ActorId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL REFERENCES dbo.[User](UserId),
    Note NVARCHAR(1000) NULL CHECK(LEN(LTRIM(RTRIM(Note))) > 0),
    UNIQUE(ClaimId, StepNumber)
);

CREATE INDEX IX_Device_Stock
    ON dbo.Device(ProductId, VariantId, Status, ReceivedAt);

CREATE INDEX IX_OrderLine_Order
    ON dbo.OrderLine(OrderId);

CREATE INDEX IX_OrderLine_SKU
    ON dbo.OrderLine(ProductId, VariantId, OrderId)
    INCLUDE(Quantity);

CREATE INDEX IX_Allocation_Line
    ON dbo.DeviceAllocation(OrderLineId)
    INCLUDE(IsCurrent);

CREATE INDEX IX_Order_Status
    ON dbo.SalesOrder(Status, CompletedAt);

CREATE INDEX IX_ReceiptLine_Receipt
    ON dbo.ReceiptLine(ReceiptId);

CREATE INDEX IX_Claim_History
    ON dbo.WarrantyClaimHistory(ClaimId, OccurredAt);
GO

-- ============================================================
-- ĐỐI TƯỢNG: dbo.ManagementId
--
-- Sequence không liên tục và không hoàn lại khi rollback; mã mới vẫn gồm 13 chữ số.
-- ============================================================

CREATE SEQUENCE dbo.ManagementId
    AS BIGINT
    START WITH 1900000000000
    INCREMENT BY 1
    MINVALUE 1000000000000
    MAXVALUE 9999999999999
    NO CYCLE;
GO

-- ============================================================
-- ĐỐI TƯỢNG: dbo.StockInput
-- ============================================================

CREATE TYPE dbo.StockInput AS TABLE(
    IMEI VARCHAR(15) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY,
    ProductId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL,
    VariantId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL,
    UnitCost DECIMAL(18, 0) NULL CHECK(UnitCost >= 0),
    Origin VARCHAR(50) NOT NULL DEFAULT 'manual');
GO

-- ============================================================
-- ĐỐI TƯỢNG: dbo.OrderInput
-- ============================================================

CREATE TYPE dbo.OrderInput AS TABLE(
    ProductId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL,
    VariantId CHAR(13) COLLATE Latin1_General_100_BIN2 NOT NULL,
    Quantity INT NOT NULL CHECK(Quantity BETWEEN 1 AND 500),
    PRIMARY KEY(ProductId, VariantId));
GO
