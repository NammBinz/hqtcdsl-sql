-- ============================================================
-- BÀI SQL SERVER V2: TOÀN BỘ MÃ SQL VÀ DỮ LIỆU MẪU
--
-- Gồm DDL, DML, hàm, thủ tục, trigger, chỉ mục và truy vấn.
-- Chạy F5 trong SSMS: chọn file này hoặc các file 01 đến 05.
-- Không cần chế độ SQLCMD hay kết nối database project.
-- Không tự chạy kiểm thử hoặc giao dịch thực hành.
-- ============================================================


-- ============================================================
-- PHẦN: 01_schema.sql
-- ============================================================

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


-- ============================================================
-- PHẦN: 02_functions.sql
-- ============================================================

-- ============================================================
-- CÁC HÀM XỬ LÝ NGHIỆP VỤ
-- ============================================================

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
-- HÀM: TÍNH TỒN SẴN BÁN THEO PHIÊN BẢN
--
-- Tồn sẵn bán = số máy available - số lượng giữ chỗ chưa được gán máy.
-- ============================================================

CREATE FUNCTION dbo.fn_AvailableStock(
    @ProductId CHAR(13),
    @VariantId CHAR(13)
)
RETURNS BIGINT
AS
BEGIN
    DECLARE @physical BIGINT = (
        SELECT COUNT_BIG(*)
        FROM dbo.Device d
        WHERE d.ProductId = @ProductId
            AND d.VariantId = @VariantId
            AND d.Status = 'available'
            AND d.HistoricalOnly = 0
            AND NOT EXISTS(
                SELECT 1
                FROM dbo.DeviceAllocation a
                WHERE a.DeviceId = d.DeviceId
                    AND a.IsCurrent = 1
            )
    );

    DECLARE @holds BIGINT = (
        SELECT COALESCE(SUM(CONVERT(BIGINT, l.Quantity) - x.Allocated), 0)
        FROM dbo.OrderLine l
        JOIN dbo.SalesOrder o ON o.OrderId = l.OrderId
        CROSS APPLY(
            SELECT COUNT_BIG(*) Allocated
            FROM dbo.DeviceAllocation a
            WHERE a.OrderLineId = l.OrderLineId
                AND a.IsCurrent = 1
        ) x
        WHERE l.ProductId = @ProductId
            AND l.VariantId = @VariantId
            AND o.Status IN ('pending', 'confirmed')
    );

    RETURN @physical - @holds;
END;
GO

-- ============================================================
-- HÀM: TÍNH TỔNG TIỀN ĐƠN HÀNG
--
-- Giá thỏa thuận không thay đổi khi sửa giá trong danh mục sản phẩm.
-- ============================================================

CREATE FUNCTION dbo.fn_OrderTotal(
    @OrderId CHAR(13)
)
RETURNS DECIMAL(18, 0)
AS
BEGIN
    RETURN(
        SELECT
            COALESCE(
                (
                    SELECT SUM(CONVERT(DECIMAL(18, 0), l.Quantity) * l.UnitPriceAtOrder)
                    FROM dbo.OrderLine l
                    WHERE l.OrderId = o.OrderId
                ),
                0
            )
            - COALESCE(o.DiscountAmount, 0)
        FROM dbo.SalesOrder o
        WHERE o.OrderId = @OrderId
    );
END;
GO

-- ============================================================
-- HÀM: KIỂM TRA QUYỀN BẢO HÀNH TẠI MỘT THỜI ĐIỂM
--
-- Kiểm tra đúng máy và lần bán trong khoảng [bắt đầu, hết hạn); truyền thời điểm để kiểm thử được.
-- ============================================================

CREATE FUNCTION dbo.fn_IsWarrantyValid(
    @WarrantyId CHAR(13),
    @At DATETIME2(3)
)
RETURNS BIT
AS
BEGIN
    RETURN CASE
        WHEN EXISTS(
            SELECT 1
            FROM dbo.Warranty w
            JOIN dbo.DeviceAllocation a ON a.AllocationId = w.AllocationId
            JOIN dbo.OrderLine l ON l.OrderLineId = a.OrderLineId
            JOIN dbo.SalesOrder o ON o.OrderId = l.OrderId
            JOIN dbo.Device d ON d.DeviceId = a.DeviceId
            WHERE w.WarrantyId = @WarrantyId
                AND w.Status = 'issued'
                AND a.Evidence = 'shipped_snapshot'
                AND d.HistoricalOnly = 0
                AND o.Status IN ('delivered', 'completed')
                AND @At >= w.StartedAt
                AND @At < w.ExpiresAt
        ) THEN 1
        ELSE 0
    END;
END;
GO


-- ============================================================
-- PHẦN: 03_triggers.sql
-- ============================================================

-- ============================================================
-- CÁC TRIGGER KIỂM SOÁT TOÀN VẸN DỮ LIỆU
-- ============================================================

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
-- TRIGGER: KIỂM TRA QUY TẮC ĐƠN HÀNG
--
-- Kiểm tra toàn bộ tập inserted/deleted, không giả định chỉ có một dòng.
-- ============================================================

CREATE TRIGGER dbo.tr_OrderRules
    ON dbo.SalesOrder
    AFTER INSERT, UPDATE, DELETE
    AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS(
        SELECT 1
        FROM deleted d
        WHERE NOT EXISTS(
            SELECT 1
            FROM inserted i
            WHERE i.OrderId = d.OrderId
        )
    )
        THROW 51100, N'Khong xoa lich su don hang.', 1;

    IF EXISTS(
        SELECT 1
        FROM inserted i
        LEFT JOIN deleted d ON d.OrderId = i.OrderId
        JOIN dbo.[User] u WITH(UPDLOCK, HOLDLOCK) ON u.UserId = i.CustomerId
        WHERE d.OrderId IS NULL
            AND (i.Status <> 'pending'
            OR i.IsImported <> 0
            OR u.IsActive = 0
            OR u.Role <> 'customer')
    )
        THROW 51101, N'Khach bi khoa/sai vai tro hoac don moi khong pending.', 1;

    IF EXISTS(
        SELECT 1
        FROM inserted i
        JOIN deleted d ON d.OrderId = i.OrderId
        WHERE i.CustomerId <> d.CustomerId
            OR i.IsImported <> d.IsImported
            OR i.PaymentMethod <> d.PaymentMethod
            OR ISNULL(i.DiscountAmount, - 1) <> ISNULL(d.DiscountAmount, - 1)
            OR (i.Status <> d.Status
            AND NOT((d.Status = 'pending'
            AND i.Status = 'confirmed')
            OR (d.Status = 'confirmed'
            AND i.Status = 'shipping')
            OR (d.Status = 'shipping'
            AND i.Status = 'delivered')
            OR (d.Status = 'delivered'
            AND i.Status = 'completed')))
    )
        THROW 51102, N'Khong doi khach/nguon/gia hoac chuyen trang thai sai luong.', 1;

    IF EXISTS(
        SELECT 1
        FROM inserted i
        WHERE i.Status IN ('confirmed', 'shipping', 'delivered', 'completed')
            AND (NOT EXISTS(
                SELECT 1
                FROM dbo.OrderLine l
                WHERE l.OrderId = i.OrderId
            )
            OR EXISTS(
                SELECT 1
                FROM dbo.OrderLine l
                WHERE l.OrderId = i.OrderId
                    AND l.Quantity <> (
                        SELECT COUNT_BIG(*)
                        FROM dbo.DeviceAllocation a
                        WHERE a.OrderLineId = l.OrderLineId
                            AND a.IsCurrent = 1
                    )
            ))
    )
        THROW 51103, N'Can du IMEI cho moi dong truoc khi xac nhan/giao hang.', 1;

    IF EXISTS(
        SELECT 1
        FROM inserted i
        WHERE dbo.fn_OrderTotal(i.OrderId) < 0
    )
        THROW 51104, N'Giam gia vuot tong tien hang.', 1;
END;
GO

-- ============================================================
-- TRIGGER: KIỂM TRA PHÂN BỔ IMEI
-- ============================================================

CREATE TRIGGER dbo.tr_AllocationRules
    ON dbo.DeviceAllocation
    AFTER INSERT, UPDATE, DELETE
    AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS(
        SELECT 1
        FROM deleted d
        WHERE NOT EXISTS(
            SELECT 1
            FROM inserted i
            WHERE i.AllocationId = d.AllocationId
        )
    )
        THROW 51110, N'Khong xoa lich su phan bo.', 1;

    IF EXISTS(
        SELECT 1
        FROM inserted i
        JOIN deleted d ON d.AllocationId = i.AllocationId
        WHERE i.DeviceId <> d.DeviceId
            OR i.OrderLineId <> d.OrderLineId
            OR i.IsCurrent <> d.IsCurrent
            OR ISNULL(i.AllocatedAt, '19000101') <> ISNULL(d.AllocatedAt, '19000101')
            OR d.Evidence <> 'assignment'
            OR i.Evidence <> 'shipped_snapshot'
    )
        THROW 51111, N'Chi duoc chot snapshot cua phan bo hien hanh khi xuat giao.', 1;

    IF EXISTS(
        SELECT 1
        FROM inserted i
        JOIN dbo.OrderLine l ON l.OrderLineId = i.OrderLineId
        JOIN dbo.SalesOrder o WITH(UPDLOCK, HOLDLOCK) ON o.OrderId = l.OrderId
        JOIN dbo.Device v WITH(UPDLOCK, HOLDLOCK) ON v.DeviceId = i.DeviceId
        LEFT JOIN deleted old ON old.AllocationId = i.AllocationId
        WHERE v.ProductId <> l.ProductId
            OR v.VariantId <> l.VariantId
            OR v.HistoricalOnly = 1
            OR i.IsCurrent <> 1
            OR (old.AllocationId IS NULL
            AND (o.Status <> 'pending'
            OR v.Status <> 'available'
            OR i.Evidence <> 'assignment'))
            OR (old.AllocationId IS NOT NULL
            AND (o.Status <> 'confirmed'
            OR v.Status <> 'allocated'))
    )
        THROW 51112, N'May sai SKU, khong san ban hoac don sai trang thai.', 1;

    IF EXISTS(
        SELECT 1
        FROM dbo.OrderLine l WITH(UPDLOCK, HOLDLOCK)
        WHERE EXISTS(
            SELECT 1
            FROM inserted i
            WHERE i.OrderLineId = l.OrderLineId
        )
            AND l.Quantity < (
                SELECT COUNT_BIG(*)
                FROM dbo.DeviceAllocation a
                WHERE a.OrderLineId = l.OrderLineId
                    AND a.IsCurrent = 1
            )
    )
        THROW 51113, N'Phan bo vuot so luong dat.', 1;
END;
GO

-- ============================================================
-- TRIGGER: KIỂM TRA PHIẾU BẢO HÀNH
-- ============================================================

CREATE TRIGGER dbo.tr_WarrantyClaimRules
    ON dbo.WarrantyClaim
    AFTER INSERT, UPDATE, DELETE
    AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS(
        SELECT 1
        FROM deleted d
        WHERE NOT EXISTS(
            SELECT 1
            FROM inserted i
            WHERE i.ClaimId = d.ClaimId
        )
    )
        THROW 51120, N'Khong xoa phieu bao hanh.', 1;

    IF EXISTS(
        SELECT 1
        FROM inserted i
        LEFT JOIN deleted d ON d.ClaimId = i.ClaimId
        JOIN dbo.[User] u ON u.UserId = i.ReceivedBy
        WHERE d.ClaimId IS NULL
            AND (i.Status <> 'received'
            OR u.Role NOT IN ('admin', 'staff')
            OR u.IsActive = 0
            OR dbo.fn_IsWarrantyValid(i.WarrantyId, i.ReceivedAt) = 0)
    )
        THROW 51121, N'Quyen bao hanh/nguoi tiep nhan khong hop le.', 1;

    IF EXISTS(
        SELECT 1
        FROM inserted i
        JOIN deleted d ON d.ClaimId = i.ClaimId
        WHERE i.WarrantyId <> d.WarrantyId
            OR i.ReceivedBy <> d.ReceivedBy
            OR i.ReceivedAt <> d.ReceivedAt
            OR i.ReportedIssue <> d.ReportedIssue
            OR (i.Status <> d.Status
            AND NOT((d.Status = 'received'
            AND i.Status IN ('inspecting', 'rejected'))
            OR (d.Status = 'inspecting'
            AND i.Status IN ('repairing', 'rejected'))
            OR (d.Status = 'repairing'
            AND i.Status = 'ready')
            OR (d.Status = 'ready'
            AND i.Status = 'returned')))
    )
        THROW 51122, N'Buoc xu ly bao hanh sai hoac thay doi thong tin tiep nhan.', 1;

    -- UQ_Claim_Open ngăn hai phiếu đang mở cho cùng một quyền bảo hành.
END;
GO


-- ============================================================
-- PHẦN: 04_procedures.sql
-- ============================================================

-- ============================================================
-- CÁC THỦ TỤC XỬ LÝ NGHIỆP VỤ
-- ============================================================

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
-- THỦ TỤC: NHẬP KHO
--
-- Bộ gồm 8 thủ tục; ActorId/CustomerId do bên gọi tin cậy cung cấp, không thay thế đăng nhập.
-- Mỗi thủ tục sở hữu giao dịch riêng và từ chối giao dịch ngoài; không COMMIT giao dịch của bên gọi.
-- ============================================================

CREATE PROCEDURE dbo.usp_ReceiveStock
    @ActorId CHAR(13),
    @Rows dbo.StockInput READONLY,
    @ReceiptId CHAR(13) OUTPUT,
    @SupplierId CHAR(13) = NULL,
    @Note NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET ANSI_NULLS ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET ARITHABORT ON;
    SET NUMERIC_ROUNDABORT OFF;
    SET @ReceiptId = NULL;

    IF @@TRANCOUNT <> 0
        THROW 51200, N'Goi procedure ngoai transaction khac.', 1;

    BEGIN TRY
        BEGIN TRAN;

        DECLARE
            @rc INT,
            @now DATETIME2(3) = SYSUTCDATETIME();

        EXEC @rc = sys.sp_getapplock
            @Resource = N'TechMobile.SQLStudy.v2.Write',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @rc < 0
            THROW 51201, N'Khong lay duoc khoa nghiep vu.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM dbo.[User]
            WHERE UserId = @ActorId
                AND IsActive = 1
                AND Role = 'admin'
        )
            THROW 51202, N'Chi admin duoc nhap kho.', 1;

        IF @SupplierId IS NOT NULL
        AND NOT EXISTS(
            SELECT 1
            FROM dbo.Supplier
            WHERE SupplierId = @SupplierId
                AND IsActive = 1
        )
            THROW 51203, N'Nha cung cap khong hop le.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM @Rows
        )
        OR (
            SELECT COUNT(*)
            FROM @Rows
        ) > 500
            THROW 51204, N'Phieu can 1-500 may.', 1;

        IF EXISTS(
            SELECT 1
            FROM @Rows r
            JOIN dbo.Device d ON d.IMEI = r.IMEI
        )
            THROW 51205, N'IMEI da ton tai.', 1;

        IF EXISTS(
            SELECT 1
            FROM @Rows
            WHERE DATALENGTH(IMEI) <> 15
                OR IMEI LIKE '%[^0-9]%'
                OR Origin NOT IN ('manual', 'demo_generated')
        )
            THROW 51206, N'IMEI/nguon nhap khong hop le.', 1;

        IF EXISTS(
            SELECT r.IMEI
            FROM @Rows r
            CROSS JOIN(VALUES (1), (2), (3), (4), (5), (6), (7), (8), (9), (10), (11), (12), (13), (14), (15)) p(n)
            GROUP BY r.IMEI
            HAVING SUM(
                CASE
                    WHEN n % 2 = 0 THEN
                        CASE
                            WHEN (ASCII(SUBSTRING(r.IMEI, n, 1)) - 48) * 2 > 9 THEN (ASCII(SUBSTRING(r.IMEI, n, 1)) - 48) * 2 - 9
                            ELSE (ASCII(SUBSTRING(r.IMEI, n, 1)) - 48) * 2
                        END
                    ELSE ASCII(SUBSTRING(r.IMEI, n, 1)) - 48
                END
            ) % 10 <> 0
        )
            THROW 51207, N'IMEI sai checksum Luhn.', 1;

        IF EXISTS(
            SELECT 1
            FROM @Rows r
            LEFT JOIN dbo.Variant v ON v.ProductId = r.ProductId
                AND v.VariantId = r.VariantId
            LEFT JOIN dbo.Product p ON p.ProductId = v.ProductId
            WHERE v.VariantId IS NULL
                OR v.IsActive = 0
                OR p.IsActive = 0
        )
            THROW 51208, N'SKU khong ton tai/ngung ban.', 1;
        SET @ReceiptId = CONVERT(CHAR(13), NEXT VALUE FOR dbo.ManagementId);

        WHILE EXISTS(
            SELECT 1
            FROM dbo.PurchaseReceipt
            WHERE ReceiptId = @ReceiptId
        )
            SET @ReceiptId = CONVERT(CHAR(13), NEXT VALUE FOR dbo.ManagementId);

        INSERT dbo.PurchaseReceipt(
            ReceiptId,
            SupplierId,
            ReceivedAt,
            ReceivedBy,
            Note
        )
        VALUES
            (@ReceiptId, @SupplierId, @now, @ActorId, @Note);

        DECLARE
            @imei VARCHAR(15),
            @p CHAR(13),
            @v CHAR(13),
            @cost DECIMAL(18, 0),
            @origin VARCHAR(50),
            @line UNIQUEIDENTIFIER;

        DECLARE stock_cursor CURSOR LOCAL FAST_FORWARD
            FOR SELECT IMEI,
                    ProductId,
                    VariantId,
                    UnitCost,
                    Origin
                FROM @Rows;

        OPEN stock_cursor;
        FETCH NEXT FROM stock_cursor INTO @imei, @p, @v, @cost, @origin;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @line = NEWID();

            INSERT dbo.ReceiptLine(
                ReceiptLineId,
                ReceiptId,
                UnitCostAtReceipt
            )
            VALUES
                (@line, @ReceiptId, @cost);

            INSERT dbo.Device(
                ProductId,
                VariantId,
                ReceiptLineId,
                IMEI,
                ReceivedAt,
                PurchaseCost,
                CostSource,
                Origin
            )
            VALUES
                (@p, @v, @line, @imei, @now, @cost, CASE WHEN @cost IS NULL THEN NULL ELSE N'receipt' END, @origin);
            FETCH NEXT FROM stock_cursor INTO @imei, @p, @v, @cost, @origin;
        END;
        CLOSE stock_cursor;
        DEALLOCATE stock_cursor;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK;
        SET @ReceiptId = NULL;

        THROW;
    END CATCH;
END;
GO

-- ============================================================
-- THỦ TỤC: ĐẶT HÀNG
-- ============================================================

CREATE PROCEDURE dbo.usp_PlaceOrder
    @CustomerId CHAR(13),
    @Rows dbo.OrderInput READONLY,
    @OrderId CHAR(13) OUTPUT,
    @PaymentMethod VARCHAR(4) = 'COD'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET ANSI_NULLS ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET ARITHABORT ON;
    SET NUMERIC_ROUNDABORT OFF;
    SET @OrderId = NULL;

    IF @@TRANCOUNT <> 0
        THROW 51200, N'Goi procedure ngoai transaction khac.', 1;

    BEGIN TRY
        BEGIN TRAN;

        DECLARE
            @rc INT,
            @now DATETIME2(3) = SYSUTCDATETIME();

        EXEC @rc = sys.sp_getapplock
            @Resource = N'TechMobile.SQLStudy.v2.Write',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @rc < 0
            THROW 51201, N'Khong lay duoc khoa nghiep vu.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM dbo.[User]
            WHERE UserId = @CustomerId
                AND IsActive = 1
                AND Role = 'customer'
        )
            THROW 51210, N'Khach hang khong hop le.', 1;

        IF @PaymentMethod IS NULL
        OR @PaymentMethod NOT IN ('COD', 'BANK')
            THROW 51211, N'Phuong thuc thanh toan khong hop le.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM @Rows
        )
        OR (
            SELECT SUM(CONVERT(BIGINT, Quantity))
            FROM @Rows
        ) > 500
            THROW 51212, N'Don can 1-500 may.', 1;

        IF EXISTS(
            SELECT 1
            FROM @Rows r
            LEFT JOIN dbo.Variant v ON v.ProductId = r.ProductId
                AND v.VariantId = r.VariantId
            LEFT JOIN dbo.Product p ON p.ProductId = v.ProductId
            WHERE v.VariantId IS NULL
                OR v.IsActive = 0
                OR p.IsActive = 0
                OR dbo.fn_AvailableStock(r.ProductId, r.VariantId) < r.Quantity
        )
            THROW 51213, N'SKU ngung ban hoac khong du ton.', 1;
        SET @OrderId = CONVERT(CHAR(13), NEXT VALUE FOR dbo.ManagementId);

        WHILE EXISTS(
            SELECT 1
            FROM dbo.SalesOrder
            WHERE OrderId = @OrderId
        )
            SET @OrderId = CONVERT(CHAR(13), NEXT VALUE FOR dbo.ManagementId);

        INSERT dbo.SalesOrder(
            OrderId,
            CustomerId,
            PaymentMethod,
            DiscountAmount,
            CreatedAt
        )
        VALUES
            (@OrderId, @CustomerId, @PaymentMethod, 0, @now);

        INSERT dbo.OrderLine(
            OrderId,
            ProductId,
            VariantId,
            Quantity,
            UnitPriceAtOrder,
            WarrantyMonthsAtOrder
        )
        SELECT @OrderId,
            v.ProductId,
            v.VariantId,
            r.Quantity,
            v.SalePrice,
            v.WarrantyMonths
        FROM @Rows r
        JOIN dbo.Variant v ON v.ProductId = r.ProductId
            AND v.VariantId = r.VariantId;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK;
        SET @OrderId = NULL;

        THROW;
    END CATCH;
END;
GO

-- ============================================================
-- THỦ TỤC: XÁC NHẬN ĐƠN VÀ PHÂN BỔ MÁY
-- ============================================================

CREATE PROCEDURE dbo.usp_ConfirmOrder
    @ActorId CHAR(13),
    @OrderId CHAR(13)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET ANSI_NULLS ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET ARITHABORT ON;
    SET NUMERIC_ROUNDABORT OFF;

    IF @@TRANCOUNT <> 0
        THROW 51200, N'Goi procedure ngoai transaction khac.', 1;

    BEGIN TRY
        BEGIN TRAN;

        DECLARE
            @rc INT,
            @now DATETIME2(3) = SYSUTCDATETIME();

        EXEC @rc = sys.sp_getapplock
            @Resource = N'TechMobile.SQLStudy.v2.Write',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @rc < 0
            THROW 51201, N'Khong lay duoc khoa nghiep vu.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM dbo.[User]
            WHERE UserId = @ActorId
                AND IsActive = 1
                AND Role IN ('admin', 'staff')
        )
            THROW 51202, N'Can nhan vien dang hoat dong.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM dbo.SalesOrder WITH(UPDLOCK, HOLDLOCK)
            WHERE OrderId = @OrderId
                AND Status = 'pending'
        )
            THROW 51220, N'Don khong o trang thai pending.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM dbo.OrderLine
            WHERE OrderId = @OrderId
        )
            THROW 51221, N'Don rong.', 1;

        IF EXISTS(
            SELECT 1
            FROM dbo.OrderLine l
            JOIN dbo.Variant v ON v.ProductId = l.ProductId
                AND v.VariantId = l.VariantId
            JOIN dbo.Product p ON p.ProductId = v.ProductId
            WHERE l.OrderId = @OrderId
                AND (v.IsActive = 0
                OR p.IsActive = 0
                OR (
                    SELECT COUNT_BIG(*)
                    FROM dbo.Device d
                    WHERE d.ProductId = l.ProductId
                        AND d.VariantId = l.VariantId
                        AND d.Status = 'available'
                        AND d.HistoricalOnly = 0
                        AND NOT EXISTS(
                            SELECT 1
                            FROM dbo.DeviceAllocation a
                            WHERE a.DeviceId = d.DeviceId
                                AND a.IsCurrent = 1
                        )
                ) < l.Quantity)
        )
            THROW 51222, N'Khong du may de xac nhan toan don.', 1;

        INSERT dbo.DeviceAllocation(
            OrderLineId,
            DeviceId,
            AllocatedAt
        )
        SELECT l.OrderLineId,
            pick.DeviceId,
            @now
        FROM dbo.OrderLine l
        CROSS APPLY(
            SELECT TOP(l.Quantity) d.DeviceId
            FROM dbo.Device d WITH(UPDLOCK, HOLDLOCK)
            WHERE d.ProductId = l.ProductId
                AND d.VariantId = l.VariantId
                AND d.Status = 'available'
                AND d.HistoricalOnly = 0
                AND NOT EXISTS(
                    SELECT 1
                    FROM dbo.DeviceAllocation a
                    WHERE a.DeviceId = d.DeviceId
                        AND a.IsCurrent = 1
                )
            ORDER BY CASE WHEN d.ReceivedAt IS NULL THEN 1 ELSE 0 END, d.ReceivedAt, d.DeviceId
        ) pick
        WHERE l.OrderId = @OrderId;

        UPDATE d
            SET Status = 'allocated'
        FROM dbo.Device d
        JOIN dbo.DeviceAllocation a ON a.DeviceId = d.DeviceId
        JOIN dbo.OrderLine l ON l.OrderLineId = a.OrderLineId
        WHERE l.OrderId = @OrderId
            AND a.IsCurrent = 1;

        UPDATE dbo.SalesOrder
            SET Status = 'confirmed',
                ConfirmedAt = @now
        WHERE OrderId = @OrderId;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK;

        THROW;
    END CATCH;
END;
GO

-- ============================================================
-- THỦ TỤC: XUẤT GIAO ĐƠN HÀNG
-- ============================================================

CREATE PROCEDURE dbo.usp_ShipOrder
    @ActorId CHAR(13),
    @OrderId CHAR(13)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET ANSI_NULLS ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET ARITHABORT ON;
    SET NUMERIC_ROUNDABORT OFF;

    IF @@TRANCOUNT <> 0
        THROW 51200, N'Goi procedure ngoai transaction khac.', 1;

    BEGIN TRY
        BEGIN TRAN;

        DECLARE
            @rc INT,
            @now DATETIME2(3) = SYSUTCDATETIME();

        EXEC @rc = sys.sp_getapplock
            @Resource = N'TechMobile.SQLStudy.v2.Write',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @rc < 0
            THROW 51201, N'Khong lay duoc khoa nghiep vu.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM dbo.[User]
            WHERE UserId = @ActorId
                AND IsActive = 1
                AND Role IN ('admin', 'staff')
        )
            THROW 51202, N'Can nhan vien dang hoat dong.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM dbo.SalesOrder WITH(UPDLOCK, HOLDLOCK)
            WHERE OrderId = @OrderId
                AND Status = 'confirmed'
        )
            THROW 51220, N'Don khong o trang thai confirmed.', 1;

        IF EXISTS(
            SELECT 1
            FROM dbo.DeviceAllocation a
            JOIN dbo.OrderLine l ON l.OrderLineId = a.OrderLineId
            JOIN dbo.Device d ON d.DeviceId = a.DeviceId
            WHERE l.OrderId = @OrderId
                AND a.IsCurrent = 1
                AND (d.Status <> 'allocated'
                OR d.HistoricalOnly = 1)
        )
            THROW 51223, N'May chua o trang thai da phan bo.', 1;

        UPDATE a
            SET Evidence = 'shipped_snapshot',
                CostSnapshot = d.PurchaseCost,
                CostSnapshotSource = d.CostSource
        FROM dbo.DeviceAllocation a
        JOIN dbo.Device d ON d.DeviceId = a.DeviceId
        JOIN dbo.OrderLine l ON l.OrderLineId = a.OrderLineId
        WHERE l.OrderId = @OrderId
            AND a.IsCurrent = 1;

        UPDATE d
            SET Status = 'shipping'
        FROM dbo.Device d
        JOIN dbo.DeviceAllocation a ON a.DeviceId = d.DeviceId
        JOIN dbo.OrderLine l ON l.OrderLineId = a.OrderLineId
        WHERE l.OrderId = @OrderId
            AND a.IsCurrent = 1;

        UPDATE dbo.SalesOrder
            SET Status = 'shipping',
                ShippedAt = @now
        WHERE OrderId = @OrderId;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK;

        THROW;
    END CATCH;
END;
GO

-- ============================================================
-- THỦ TỤC: GHI NHẬN GIAO THÀNH CÔNG
-- ============================================================

CREATE PROCEDURE dbo.usp_DeliverOrder
    @ActorId CHAR(13),
    @OrderId CHAR(13)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET ANSI_NULLS ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET ARITHABORT ON;
    SET NUMERIC_ROUNDABORT OFF;

    IF @@TRANCOUNT <> 0
        THROW 51200, N'Goi procedure ngoai transaction khac.', 1;

    BEGIN TRY
        BEGIN TRAN;

        DECLARE
            @rc INT,
            @now DATETIME2(3) = SYSUTCDATETIME();

        EXEC @rc = sys.sp_getapplock
            @Resource = N'TechMobile.SQLStudy.v2.Write',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @rc < 0
            THROW 51201, N'Khong lay duoc khoa nghiep vu.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM dbo.[User]
            WHERE UserId = @ActorId
                AND IsActive = 1
                AND Role IN ('admin', 'staff')
        )
            THROW 51202, N'Can nhan vien dang hoat dong.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM dbo.SalesOrder WITH(UPDLOCK, HOLDLOCK)
            WHERE OrderId = @OrderId
                AND Status = 'shipping'
        )
            THROW 51220, N'Don khong o trang thai shipping.', 1;

        IF EXISTS(
            SELECT 1
            FROM dbo.DeviceAllocation a
            JOIN dbo.OrderLine l ON l.OrderLineId = a.OrderLineId
            JOIN dbo.Device d ON d.DeviceId = a.DeviceId
            WHERE l.OrderId = @OrderId
                AND a.IsCurrent = 1
                AND (d.Status <> 'shipping'
                OR a.Evidence <> 'shipped_snapshot')
        )
            THROW 51224, N'May chua duoc xuat giao.', 1;

        IF EXISTS(
            SELECT 1
            FROM dbo.OrderLine
            WHERE OrderId = @OrderId
                AND WarrantyMonthsAtOrder IS NULL
        )
            THROW 51225, N'Thieu thoi han bao hanh da thoa thuan.', 1;

        UPDATE dbo.SalesOrder
            SET Status = 'delivered',
                DeliveredAt = @now
        WHERE OrderId = @OrderId;

        UPDATE d
            SET Status = 'sold'
        FROM dbo.Device d
        JOIN dbo.DeviceAllocation a ON a.DeviceId = d.DeviceId
        JOIN dbo.OrderLine l ON l.OrderLineId = a.OrderLineId
        WHERE l.OrderId = @OrderId
            AND a.IsCurrent = 1;

        DECLARE
            @a UNIQUEIDENTIFIER,
            @months SMALLINT,
            @w CHAR(13);

        DECLARE warranty_cursor CURSOR LOCAL FAST_FORWARD
            FOR SELECT a.AllocationId,
                    l.WarrantyMonthsAtOrder
                FROM dbo.DeviceAllocation a
                JOIN dbo.OrderLine l ON l.OrderLineId = a.OrderLineId
                WHERE l.OrderId = @OrderId
                    AND a.IsCurrent = 1;

        OPEN warranty_cursor;
        FETCH NEXT FROM warranty_cursor INTO @a, @months;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @w = CONVERT(CHAR(13), NEXT VALUE FOR dbo.ManagementId);

            WHILE EXISTS(
                SELECT 1
                FROM dbo.Warranty
                WHERE WarrantyId = @w
            )
                SET @w = CONVERT(CHAR(13), NEXT VALUE FOR dbo.ManagementId);

            INSERT dbo.Warranty(
                WarrantyId,
                AllocationId,
                StartedAt,
                ExpiresAt
            )
            VALUES
                (@w, @a, @now, DATEADD(month, @months, @now));
            FETCH NEXT FROM warranty_cursor INTO @a, @months;
        END;
        CLOSE warranty_cursor;
        DEALLOCATE warranty_cursor;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK;

        THROW;
    END CATCH;
END;
GO

-- ============================================================
-- THỦ TỤC: HOÀN THÀNH ĐƠN HÀNG
-- ============================================================

CREATE PROCEDURE dbo.usp_CompleteOrder
    @CustomerId CHAR(13),
    @OrderId CHAR(13),
    @BankPaymentVerified BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET ANSI_NULLS ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET ARITHABORT ON;
    SET NUMERIC_ROUNDABORT OFF;

    IF @@TRANCOUNT <> 0
        THROW 51200, N'Goi procedure ngoai transaction khac.', 1;

    BEGIN TRY
        BEGIN TRAN;

        DECLARE
            @rc INT,
            @now DATETIME2(3) = SYSUTCDATETIME();

        EXEC @rc = sys.sp_getapplock
            @Resource = N'TechMobile.SQLStudy.v2.Write',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @rc < 0
            THROW 51201, N'Khong lay duoc khoa nghiep vu.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM dbo.[User]
            WHERE UserId = @CustomerId
                AND IsActive = 1
                AND Role = 'customer'
        )
            THROW 51210, N'Khach hang khong hop le.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM dbo.SalesOrder WITH(UPDLOCK, HOLDLOCK)
            WHERE OrderId = @OrderId
                AND CustomerId = @CustomerId
                AND Status = 'delivered'
        )
            THROW 51230, N'Sai khach hoac don chua delivered.', 1;

        IF EXISTS(
            SELECT 1
            FROM dbo.SalesOrder
            WHERE OrderId = @OrderId
                AND PaymentMethod = 'BANK'
        )
        AND ISNULL(@BankPaymentVerified, 0) = 0
            THROW 51231, N'Can xac minh chuyen khoan truoc khi hoan thanh.', 1;

        UPDATE dbo.SalesOrder
            SET Status = 'completed',
                CompletedAt = @now,
                PaymentStatus = 'paid',
                PaidAt = COALESCE(PaidAt, @now)
        WHERE OrderId = @OrderId;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK;

        THROW;
    END CATCH;
END;
GO

-- ============================================================
-- THỦ TỤC: TIẾP NHẬN BẢO HÀNH
-- ============================================================

CREATE PROCEDURE dbo.usp_CreateWarrantyClaim
    @ActorId CHAR(13),
    @WarrantyId CHAR(13),
    @Issue NVARCHAR(1000),
    @ClaimId CHAR(13) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET ANSI_NULLS ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET ARITHABORT ON;
    SET NUMERIC_ROUNDABORT OFF;
    SET @ClaimId = NULL;

    IF @@TRANCOUNT <> 0
        THROW 51200, N'Goi procedure ngoai transaction khac.', 1;

    BEGIN TRY
        BEGIN TRAN;

        DECLARE
            @rc INT,
            @now DATETIME2(3) = SYSUTCDATETIME();

        EXEC @rc = sys.sp_getapplock
            @Resource = N'TechMobile.SQLStudy.v2.Write',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @rc < 0
            THROW 51201, N'Khong lay duoc khoa nghiep vu.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM dbo.[User]
            WHERE UserId = @ActorId
                AND IsActive = 1
                AND Role IN ('admin', 'staff')
        )
            THROW 51202, N'Can nhan vien dang hoat dong.', 1;

        IF NULLIF(LTRIM(RTRIM(@Issue)), N'') IS NULL
            THROW 51240, N'Can mo ta loi.', 1;

        IF dbo.fn_IsWarrantyValid(@WarrantyId, @now) = 0
            THROW 51241, N'Bao hanh het han/khong hop le.', 1;

        IF EXISTS(
            SELECT 1
            FROM dbo.WarrantyClaim WITH(UPDLOCK, HOLDLOCK)
            WHERE WarrantyId = @WarrantyId
                AND Status NOT IN ('returned', 'rejected')
        )
            THROW 51242, N'Da co phieu dang mo.', 1;
        SET @ClaimId = CONVERT(CHAR(13), NEXT VALUE FOR dbo.ManagementId);

        WHILE EXISTS(
            SELECT 1
            FROM dbo.WarrantyClaim
            WHERE ClaimId = @ClaimId
        )
            SET @ClaimId = CONVERT(CHAR(13), NEXT VALUE FOR dbo.ManagementId);

        INSERT dbo.WarrantyClaim(
            ClaimId,
            WarrantyId,
            ReportedIssue,
            ReceivedAt,
            ReceivedBy
        )
        VALUES
            (@ClaimId, @WarrantyId, LTRIM(RTRIM(@Issue)), @now, @ActorId);

        INSERT dbo.WarrantyClaimHistory(
            ClaimId,
            StepNumber,
            Status,
            OccurredAt,
            ActorId,
            Note
        )
        VALUES
            (@ClaimId, 1, 'received', @now, @ActorId, LTRIM(RTRIM(@Issue)));

        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK;
        SET @ClaimId = NULL;

        THROW;
    END CATCH;
END;
GO

-- ============================================================
-- THỦ TỤC: CẬP NHẬT QUÁ TRÌNH BẢO HÀNH
-- ============================================================

CREATE PROCEDURE dbo.usp_UpdateWarrantyClaim
    @ActorId CHAR(13),
    @ClaimId CHAR(13),
    @Status VARCHAR(12),
    @Note NVARCHAR(1000)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET ANSI_NULLS ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET ARITHABORT ON;
    SET NUMERIC_ROUNDABORT OFF;

    IF @@TRANCOUNT <> 0
        THROW 51200, N'Goi procedure ngoai transaction khac.', 1;

    BEGIN TRY
        BEGIN TRAN;

        DECLARE
            @rc INT,
            @now DATETIME2(3) = SYSUTCDATETIME();

        EXEC @rc = sys.sp_getapplock
            @Resource = N'TechMobile.SQLStudy.v2.Write',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @rc < 0
            THROW 51201, N'Khong lay duoc khoa nghiep vu.', 1;

        IF NOT EXISTS(
            SELECT 1
            FROM dbo.[User]
            WHERE UserId = @ActorId
                AND IsActive = 1
                AND Role IN ('admin', 'staff')
        )
            THROW 51202, N'Can nhan vien dang hoat dong.', 1;

        IF NULLIF(LTRIM(RTRIM(@Note)), N'') IS NULL
            THROW 51243, N'Can ghi chu xu ly.', 1;

        DECLARE @prior VARCHAR(12);

        SELECT @prior = Status
        FROM dbo.WarrantyClaim WITH(UPDLOCK, HOLDLOCK)
        WHERE ClaimId = @ClaimId;

        IF @prior IS NULL
            THROW 51244, N'Khong tim thay phieu.', 1;

        IF @Status IS NULL
        OR NOT((@prior = 'received'
                    AND @Status IN ('inspecting', 'rejected'))
                OR (@prior = 'inspecting'
                    AND @Status IN ('repairing', 'rejected'))
                OR (@prior = 'repairing'
                    AND @Status = 'ready')
                OR (@prior = 'ready'
                    AND @Status = 'returned'))
            THROW 51245, N'Buoc xu ly bao hanh khong hop le.', 1;

        UPDATE dbo.WarrantyClaim
            SET Status = @Status
        WHERE ClaimId = @ClaimId;

        INSERT dbo.WarrantyClaimHistory(
            ClaimId,
            StepNumber,
            Status,
            OccurredAt,
            ActorId,
            Note
        )
        SELECT @ClaimId,
            COALESCE(MAX(StepNumber), 0) + 1,
            @Status,
            @now,
            @ActorId,
            LTRIM(RTRIM(@Note))
        FROM dbo.WarrantyClaimHistory
        WHERE ClaimId = @ClaimId;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK;

        THROW;
    END CATCH;
END;
GO


-- ============================================================
-- PHẦN: 05_sample_data.sql
-- ============================================================

-- ============================================================
-- NẠP DỮ LIỆU MẪU TỪ PROJECT
-- ============================================================

-- Dữ liệu trích từ bản đọc nhất quán của TechMobile; chạy file này không cần kết nối website.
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

SET XACT_ABORT ON;

IF @@TRANCOUNT <> 0
    THROW 51400, N'Chay seed ngoai transaction khac.', 1;

BEGIN TRY
    BEGIN TRAN;

    DECLARE @rc INT;

    EXEC @rc = sys.sp_getapplock
        @Resource = N'TechMobile.SQLStudy.v2.Write',
        @LockMode = 'Exclusive',
        @LockOwner = 'Transaction',
        @LockTimeout = 10000;

    IF @rc < 0
        THROW 51401, N'Khong lay duoc khoa seed.', 1;

    IF EXISTS(
        SELECT 1
        FROM dbo.[User]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[Brand]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[Category]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[Product]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[Variant]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[Supplier]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[PurchaseReceipt]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[ReceiptLine]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[Device]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[SalesOrder]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[OrderLine]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[DeviceAllocation]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[Warranty]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[WarrantyClaim]
    )
    OR EXISTS(
        SELECT 1
        FROM dbo.[WarrantyClaimHistory]
    )
        THROW 51402, N'Chi nap nguon vao database bai hoc rong; khong ghi de.', 1;

    -- Khởi tạo lịch sử gốc: chỉ tạm tắt 3 trigger trong giao dịch nạp dữ liệu này.
    DISABLE TRIGGER dbo.tr_OrderRules
        ON dbo.SalesOrder;

    DISABLE TRIGGER dbo.tr_AllocationRules
        ON dbo.DeviceAllocation;

    DISABLE TRIGGER dbo.tr_WarrantyClaimRules
        ON dbo.WarrantyClaim;

    INSERT dbo.[User](
        [UserId],
        [FullName],
        [Role],
        [IsActive]
    )
    VALUES
        (N'1779866309897', NULL, N'customer', 1),
        (N'1780362093745', NULL, N'staff', 1),
        (N'1793941775406', NULL, N'admin', 1),
        (N'1793941775407', NULL, N'staff', 1);

    INSERT dbo.[Brand](
        [BrandName]
    )
    VALUES
        (N'Apple');

    INSERT dbo.[Category](
        [CategoryId],
        [Name]
    )
    VALUES
        (N'1793941775408', N'Apple');

    INSERT dbo.[Product](
        [ProductId],
        [BrandName],
        [CategoryId],
        [Name],
        [IsActive]
    )
    VALUES
        (N'1793941775416', N'Apple', N'1793941775408', N'iPhone 17 Pro Max', 1),
        (N'1793941775417', N'Apple', N'1793941775408', N'iPhone 17 Pro', 1),
        (N'1793941775418', N'Apple', N'1793941775408', N'iPhone Air', 1),
        (N'1793941775419', N'Apple', N'1793941775408', N'iPhone 17', 1),
        (N'1793941775420', N'Apple', N'1793941775408', N'iPhone 17e', 1),
        (N'1793941775421', N'Apple', N'1793941775408', N'iPhone 16 Pro Max', 1),
        (N'1793941775422', N'Apple', N'1793941775408', N'iPhone 15 Pro Max', 1),
        (N'1793941775423', N'Apple', N'1793941775408', N'iPhone 15 Pro', 1),
        (N'1793941775424', N'Apple', N'1793941775408', N'iPhone 14 Pro', 1),
        (N'1793941775425', N'Apple', N'1793941775408', N'iPhone 13', 1);

    INSERT dbo.[Variant](
        [ProductId],
        [VariantId],
        [Color],
        [RamGB],
        [StorageGB],
        [SalePrice],
        [WarrantyMonths],
        [IsActive]
    )
    VALUES
        (N'1793941775416', N'1793941775477', N'Cam vũ trụ', 12, 256, 34990000, 12, 1),
        (N'1793941775416', N'1793941775478', N'Xanh đậm', 12, 256, 34990000, 12, 1),
        (N'1793941775416', N'1793941775479', N'Bạc', 12, 256, 34990000, 12, 1),
        (N'1793941775416', N'1793941775480', N'Cam vũ trụ', 12, 512, 41490000, 12, 1),
        (N'1793941775416', N'1793941775481', N'Xanh đậm', 12, 512, 41390000, 12, 1),
        (N'1793941775416', N'1793941775482', N'Bạc', 12, 512, 44490000, 12, 1),
        (N'1793941775416', N'1793941775483', N'Cam vũ trụ', 12, 1024, 47490000, 12, 1),
        (N'1793941775416', N'1793941775484', N'Xanh đậm', 12, 1024, 47490000, 12, 1),
        (N'1793941775416', N'1793941775485', N'Bạc', 12, 1024, 47490000, 12, 1),
        (N'1793941775416', N'1793941775486', N'Cam vũ trụ', 12, 2048, 60490000, 12, 1),
        (N'1793941775416', N'1793941775487', N'Xanh đậm', 12, 2048, 60290000, 12, 1),
        (N'1793941775416', N'1793941775488', N'Bạc', 12, 2048, 60490000, 12, 1),
        (N'1793941775417', N'1793941775489', N'Cam vũ trụ', 12, 256, 31990000, 12, 1),
        (N'1793941775417', N'1793941775490', N'Xanh đậm', 12, 256, 31990000, 12, 1),
        (N'1793941775417', N'1793941775491', N'Bạc', 12, 256, 31990000, 12, 1),
        (N'1793941775417', N'1793941775492', N'Cam vũ trụ', 12, 512, 38490000, 12, 1),
        (N'1793941775417', N'1793941775493', N'Xanh đậm', 12, 512, 38490000, 12, 1),
        (N'1793941775417', N'1793941775494', N'Bạc', 12, 512, 38490000, 12, 1),
        (N'1793941775417', N'1793941775495', N'Cam vũ trụ', 12, 1024, 44790000, 12, 1),
        (N'1793941775417', N'1793941775496', N'Xanh đậm', 12, 1024, 44690000, 12, 1),
        (N'1793941775417', N'1793941775497', N'Bạc', 12, 1024, 44790000, 12, 1),
        (N'1793941775418', N'1793941775498', N'Đen Space Black', 12, 256, 23890000, 12, 1),
        (N'1793941775418', N'1793941775499', N'Trắng Cloud White', 12, 256, 23890000, 12, 1),
        (N'1793941775418', N'1793941775500', N'Vàng Light Gold', 12, 256, 23390000, 12, 1),
        (N'1793941775418', N'1793941775501', N'Xanh Sky Blue', 12, 256, 23890000, 12, 1),
        (N'1793941775418', N'1793941775502', N'Đen Space Black', 12, 512, 28990000, 12, 1),
        (N'1793941775418', N'1793941775503', N'Trắng Cloud White', 12, 512, 28990000, 12, 1),
        (N'1793941775418', N'1793941775504', N'Vàng Light Gold', 12, 512, 28990000, 12, 1),
        (N'1793941775418', N'1793941775505', N'Xanh Sky Blue', 12, 512, 28990000, 12, 1),
        (N'1793941775418', N'1793941775506', N'Đen Space Black', 12, 1024, 31990000, 12, 1),
        (N'1793941775418', N'1793941775507', N'Trắng Cloud White', 12, 1024, 31990000, 12, 1),
        (N'1793941775418', N'1793941775508', N'Vàng Light Gold', 12, 1024, 31990000, 12, 1),
        (N'1793941775418', N'1793941775509', N'Xanh Sky Blue', 12, 1024, 31990000, 12, 1),
        (N'1793941775419', N'1793941775510', N'Đen', 8, 256, 28690000, 12, 1),
        (N'1793941775419', N'1793941775511', N'Trắng', 8, 256, 28690000, 12, 1),
        (N'1793941775419', N'1793941775512', N'Xanh Mist Blue', 8, 256, 28690000, 12, 1),
        (N'1793941775419', N'1793941775513', N'Xanh Sage', 8, 256, 28490000, 12, 1),
        (N'1793941775419', N'1793941775514', N'Đen', 8, 512, 33990000, 12, 1),
        (N'1793941775419', N'1793941775515', N'Trắng', 8, 512, 33990000, 12, 1),
        (N'1793941775419', N'1793941775516', N'Xanh Mist Blue', 8, 512, 33990000, 12, 1),
        (N'1793941775419', N'1793941775517', N'Xanh Sage', 8, 512, 33990000, 12, 1),
        (N'1793941775420', N'1793941775518', N'Đen', 8, 256, 20990000, 12, 1),
        (N'1793941775420', N'1793941775519', N'Trắng', 8, 256, 20990000, 12, 1),
        (N'1793941775420', N'1793941775520', N'Hồng Soft Pink', 8, 256, 20990000, 12, 1),
        (N'1793941775420', N'1793941775521', N'Đen', 8, 512, 26990000, 12, 1),
        (N'1793941775420', N'1793941775522', N'Trắng', 8, 512, 26990000, 12, 1),
        (N'1793941775420', N'1793941775523', N'Hồng Soft Pink', 8, 512, 26990000, 12, 1),
        (N'1793941775421', N'1793941775524', N'Titan sa mạc', 8, 512, 38990000, 12, 1),
        (N'1793941775421', N'1793941775525', N'Titan đen', 8, 512, 37990000, 12, 1),
        (N'1793941775421', N'1793941775526', N'Titan trắng', 8, 512, 37990000, 12, 1),
        (N'1793941775421', N'1793941775527', N'Titan tự nhiên', 8, 512, 37990000, 12, 1),
        (N'1793941775421', N'1793941775528', N'Titan sa mạc', 8, 256, 30990000, 12, 1),
        (N'1793941775421', N'1793941775529', N'Titan đen', 8, 256, 30990000, 12, 1),
        (N'1793941775421', N'1793941775530', N'Titan trắng', 8, 256, 30990000, 12, 1),
        (N'1793941775421', N'1793941775531', N'Titan tự nhiên', 8, 256, 30990000, 12, 1),
        (N'1793941775421', N'1793941775532', N'Titan sa mạc', 8, 1024, 42990000, 12, 1),
        (N'1793941775421', N'1793941775533', N'Titan đen', 8, 1024, 42990000, 12, 1),
        (N'1793941775421', N'1793941775534', N'Titan trắng', 8, 1024, 42990000, 12, 1),
        (N'1793941775421', N'1793941775535', N'Titan tự nhiên', 8, 1024, 42990000, 12, 1),
        (N'1793941775422', N'1793941775536', N'Titan tự nhiên', 8, 256, 24990000, 12, 1),
        (N'1793941775422', N'1793941775537', N'Titan đen', 8, 256, 24990000, 12, 1),
        (N'1793941775422', N'1793941775538', N'Titan trắng', 8, 256, 24990000, 12, 1),
        (N'1793941775422', N'1793941775539', N'Titan xanh', 8, 256, 24990000, 12, 1),
        (N'1793941775422', N'1793941775540', N'Titan tự nhiên', 8, 512, 28490000, 12, 1),
        (N'1793941775422', N'1793941775541', N'Titan đen', 8, 512, 28490000, 12, 1),
        (N'1793941775422', N'1793941775542', N'Titan trắng', 8, 512, 28490000, 12, 1),
        (N'1793941775422', N'1793941775543', N'Titan xanh', 8, 512, 28490000, 12, 1),
        (N'1793941775422', N'1793941775544', N'Titan tự nhiên', 8, 1024, 31990000, 12, 1),
        (N'1793941775422', N'1793941775545', N'Titan đen', 8, 1024, 31990000, 12, 1),
        (N'1793941775422', N'1793941775546', N'Titan trắng', 8, 1024, 31990000, 12, 1),
        (N'1793941775422', N'1793941775547', N'Titan xanh', 8, 1024, 31990000, 12, 1),
        (N'1793941775423', N'1793941775548', N'Titan xanh', 8, 128, 22990000, 12, 1),
        (N'1793941775423', N'1793941775549', N'Titan tự nhiên', 8, 128, 22990000, 12, 1),
        (N'1793941775423', N'1793941775550', N'Titan trắng', 8, 128, 22990000, 12, 1),
        (N'1793941775423', N'1793941775551', N'Titan đen', 8, 128, 22990000, 12, 1),
        (N'1793941775423', N'1793941775552', N'Titan xanh', 8, 256, 24990000, 12, 1),
        (N'1793941775423', N'1793941775553', N'Titan tự nhiên', 8, 256, 24990000, 12, 1),
        (N'1793941775423', N'1793941775554', N'Titan trắng', 8, 256, 24990000, 12, 1),
        (N'1793941775423', N'1793941775555', N'Titan đen', 8, 256, 24990000, 12, 1),
        (N'1793941775423', N'1793941775556', N'Titan xanh', 8, 512, 29990000, 12, 1),
        (N'1793941775423', N'1793941775557', N'Titan tự nhiên', 8, 512, 29990000, 12, 1),
        (N'1793941775423', N'1793941775558', N'Titan trắng', 8, 512, 29990000, 12, 1),
        (N'1793941775423', N'1793941775559', N'Titan đen', 8, 512, 29990000, 12, 1),
        (N'1793941775424', N'1793941775560', N'Đen', 6, 128, 22990000, 12, 1),
        (N'1793941775424', N'1793941775561', N'Bạc', 6, 128, 22990000, 12, 1),
        (N'1793941775424', N'1793941775562', N'Vàng', 6, 128, 22990000, 12, 1),
        (N'1793941775424', N'1793941775563', N'Tím', 6, 128, 22990000, 12, 1),
        (N'1793941775424', N'1793941775564', N'Đen', 6, 256, 24990000, 12, 1),
        (N'1793941775424', N'1793941775565', N'Bạc', 6, 256, 24990000, 12, 1),
        (N'1793941775424', N'1793941775566', N'Vàng', 6, 256, 24990000, 12, 1),
        (N'1793941775424', N'1793941775567', N'Tím', 6, 256, 24990000, 12, 1),
        (N'1793941775424', N'1793941775568', N'Đen', 6, 512, 32990000, 12, 1),
        (N'1793941775424', N'1793941775569', N'Bạc', 6, 512, 28990000, 12, 1),
        (N'1793941775424', N'1793941775570', N'Vàng', 6, 512, 32990000, 12, 1),
        (N'1793941775424', N'1793941775571', N'Tím', 6, 512, 32990000, 12, 1),
        (N'1793941775425', N'1793941775572', N'Xanh dương', 4, 128, 13490000, 12, 1),
        (N'1793941775425', N'1793941775573', N'Đen', 4, 128, 15290000, 12, 1),
        (N'1793941775425', N'1793941775574', N'Trắng', 4, 128, 15290000, 12, 1),
        (N'1793941775425', N'1793941775575', N'Hồng', 4, 128, 13490000, 12, 1),
        (N'1793941775425', N'1793941775576', N'Xanh dương', 4, 256, 16990000, 12, 1);

    INSERT dbo.[Variant](
        [ProductId],
        [VariantId],
        [Color],
        [RamGB],
        [StorageGB],
        [SalePrice],
        [WarrantyMonths],
        [IsActive]
    )
    VALUES
        (N'1793941775425', N'1793941775577', N'Đen', 4, 256, 16990000, 12, 1),
        (N'1793941775425', N'1793941775578', N'Trắng', 4, 256, 16990000, 12, 1),
        (N'1793941775425', N'1793941775579', N'Hồng', 4, 256, 16990000, 12, 1);

    -- Supplier: nguồn không có dữ liệu, giữ bảng rỗng.
    -- PurchaseReceipt: nguồn không có dữ liệu, giữ bảng rỗng.
    -- ReceiptLine: nguồn không có dữ liệu, giữ bảng rỗng.
    INSERT dbo.[Device](
        [DeviceId],
        [ProductId],
        [VariantId],
        [ReceiptLineId],
        [IMEI],
        [Status],
        [ReceivedAt],
        [PurchaseCost],
        [CostSource],
        [Origin],
        [HistoricalOnly]
    )
    VALUES
        (N'0062fadc-10cb-4434-aab9-b30dbac30404', N'1793941775420', N'1793941775518', NULL, N'996069319204237', N'available', N'2026-10-16T04:47:49.985', 15741000, N'demo_backfill', N'demo_migration', 0),
        (N'00e704d9-3e26-4241-88d5-6cfb2874710b', N'1793941775423', N'1793941775556', NULL, N'991681701793760', N'available', N'2026-10-16T04:47:49.985', 25992000, N'demo_backfill', N'demo_migration', 0),
        (N'011e34e7-1a12-4e4e-a26c-f5126b49ee0b', N'1793941775420', N'1793941775520', NULL, N'998523925236023', N'available', N'2026-10-16T04:47:49.985', 15561000, N'demo_backfill', N'demo_migration', 0),
        (N'02012ad2-ec08-4e81-81a5-d9a8b62abb2c', N'1793941775419', N'1793941775517', NULL, N'995806624828684', N'available', N'2026-10-16T04:47:49.985', 27167000, N'demo_backfill', N'demo_migration', 0),
        (N'027c6fee-760c-4e8e-a5b4-a1cd2139dd34', N'1793941775422', N'1793941775536', NULL, N'993108541486015', N'sold', N'2026-10-16T04:47:49.985', 25192000, N'demo_backfill', N'demo_migration', 0),
        (N'02c59319-703b-46ae-88bb-081c6b710954', N'1793941775425', N'1793941775576', NULL, N'993361788174139', N'available', N'2026-10-16T04:47:49.985', 14676000, N'demo_backfill', N'demo_migration', 0),
        (N'03c497b1-1528-4de0-987d-d68d9ddca10f', N'1793941775422', N'1793941775536', NULL, N'999003626860586', N'sold', N'2026-10-16T04:47:49.985', 25192000, N'demo_backfill', N'demo_migration', 0),
        (N'05f1f6e3-ddc6-4a46-b77b-72e5e0747a8f', N'1793941775419', N'1793941775514', NULL, N'997320981267906', N'available', N'2026-10-16T04:47:49.985', 27081000, N'demo_backfill', N'demo_migration', 0),
        (N'078b7c5d-4e9b-4d50-a12f-cd029ce6999f', N'1793941775424', N'1793941775560', NULL, N'990364993872920', N'available', N'2026-10-16T04:47:49.985', 17812000, N'demo_backfill', N'demo_migration', 0),
        (N'07de71a0-6ba7-47ed-8471-8b3a99c445c8', N'1793941775420', N'1793941775520', NULL, N'995335469720517', N'available', N'2026-10-16T04:47:49.985', 15561000, N'demo_backfill', N'demo_migration', 0),
        (N'07fbf751-9789-48af-b5a5-c0d12ec5c765', N'1793941775416', N'1793941775477', NULL, N'990499170111302', N'retired', NULL, NULL, NULL, N'demo_order_backfill', 1),
        (N'082de90f-7712-46e3-9f1d-dd558fe1e8f9', N'1793941775424', N'1793941775564', NULL, N'995271383397290', N'available', N'2026-10-16T04:47:49.985', 19837000, N'demo_backfill', N'demo_migration', 0),
        (N'0d4f491a-c34a-4430-afbd-5e3eae4ce54b', N'1793941775417', N'1793941775491', NULL, N'992862640247477', N'available', N'2026-10-16T04:47:49.985', 29919000, N'demo_backfill', N'demo_migration', 0),
        (N'0d9b7770-370e-4bf9-bd75-4aa5abf9aea9', N'1793941775417', N'1793941775496', NULL, N'991211834418182', N'available', N'2026-10-16T04:47:49.985', 41013000, N'demo_backfill', N'demo_migration', 0),
        (N'0da9b93c-6f5a-42ae-a0f7-99dec57c2737', N'1793941775419', N'1793941775511', NULL, N'993214298719291', N'available', N'2026-10-16T04:47:49.985', 21233000, N'demo_backfill', N'demo_migration', 0),
        (N'108cdd95-aca8-4310-9af0-aa3afd96b32c', N'1793941775423', N'1793941775549', NULL, N'997503974053728', N'available', N'2026-10-16T04:47:49.985', 19752000, N'demo_backfill', N'demo_migration', 0),
        (N'115f1046-d02e-41ca-8926-34b8d523d29e', N'1793941775425', N'1793941775574', NULL, N'992372042363765', N'available', N'2026-10-16T04:47:49.985', 11828000, N'demo_backfill', N'demo_migration', 0),
        (N'1242ba04-fc99-4f00-9c1f-a213653052be', N'1793941775419', N'1793941775516', NULL, N'996551225642626', N'available', N'2026-10-16T04:47:49.985', 26909000, N'demo_backfill', N'demo_migration', 0),
        (N'1308b1ad-d9c2-472b-9435-d2c49f2c4fbf', N'1793941775416', N'1793941775477', NULL, N'998610306214255', N'available', N'2026-10-23T04:30:06.237', 31532000, N'demo_backfill', N'demo_generated', 0),
        (N'166c8300-0555-4972-98dc-b861fcba3fd5', N'1793941775418', N'1793941775509', NULL, N'990001563534270', N'available', N'2026-10-16T04:47:49.985', 40999000, N'demo_backfill', N'demo_migration', 0),
        (N'1784b04f-6e5e-4720-a2ae-7ddd222672fe', N'1793941775422', N'1793941775536', NULL, N'997511030664248', N'retired', NULL, NULL, NULL, N'demo_order_backfill', 1),
        (N'192824bc-4a8f-4cd1-a578-6188618fc039', N'1793941775420', N'1793941775519', NULL, N'991269843168164', N'available', N'2026-10-16T04:47:49.985', 15471000, N'demo_backfill', N'demo_migration', 0),
        (N'1941077e-30c3-4006-aea4-735932876439', N'1793941775425', N'1793941775573', NULL, N'995799895721367', N'available', N'2026-10-16T04:47:49.985', 11739000, N'demo_backfill', N'demo_migration', 0),
        (N'19a00c56-7b97-483b-a314-746b7d3db77b', N'1793941775417', N'1793941775489', NULL, N'999559172362343', N'retired', NULL, NULL, NULL, N'demo_order_backfill', 1),
        (N'1a2e1629-15d0-4a78-93ee-0c82bc99e75d', N'1793941775423', N'1793941775558', NULL, N'994922691660834', N'available', N'2026-10-16T04:47:49.985', 25832000, N'demo_backfill', N'demo_migration', 0),
        (N'1a41888a-876e-48de-8574-3a1b9d3395fa', N'1793941775425', N'1793941775576', NULL, N'991566717561345', N'available', N'2026-10-16T04:47:49.985', 14676000, N'demo_backfill', N'demo_migration', 0),
        (N'1aaac6d3-50a5-4453-9ac9-5c4d900b924a', N'1793941775418', N'1793941775503', NULL, N'996851075388910', N'available', N'2026-10-16T04:47:49.985', 33607000, N'demo_backfill', N'demo_migration', 0),
        (N'1ac0bf2d-5947-46d1-afb1-f5a531a8b790', N'1793941775421', N'1793941775532', NULL, N'996429165421386', N'available', N'2026-10-16T04:47:49.985', 37392000, N'demo_backfill', N'demo_migration', 0),
        (N'1e1c9039-f6a3-4e48-b359-e32ff256d088', N'1793941775422', N'1793941775536', NULL, N'990715923190511', N'sold', N'2026-10-16T04:47:49.985', 25192000, N'demo_backfill', N'demo_migration', 0),
        (N'1e7f8267-d701-4727-9ba5-8fbd00bfdc0a', N'1793941775416', N'1793941775480', NULL, N'992545627152493', N'available', N'2026-10-16T04:47:49.985', 36761000, N'demo_backfill', N'demo_migration', 0),
        (N'1ef0c1e9-8630-40d4-9782-ae7d3bc90620', N'1793941775425', N'1793941775577', NULL, N'994196776664512', N'available', N'2026-10-16T04:47:49.985', 14409000, N'demo_backfill', N'demo_migration', 0),
        (N'1f0e0f8d-3c68-49d1-ae3a-33f7cb92edab', N'1793941775420', N'1793941775522', NULL, N'993124494500983', N'available', N'2026-10-16T04:47:49.985', 19971000, N'demo_backfill', N'demo_migration', 0),
        (N'1fbe46d8-d01a-4354-85b3-c38ba4ac7b23', N'1793941775424', N'1793941775560', NULL, N'993395107926019', N'retired', NULL, NULL, NULL, N'demo_order_backfill', 1),
        (N'1fc70eba-8a02-4438-a66b-7220a95d4541', N'1793941775425', N'1793941775573', NULL, N'990814303595496', N'available', N'2026-10-16T04:47:49.985', 11739000, N'demo_backfill', N'demo_migration', 0),
        (N'21dc65e6-ecc5-429b-912d-b64dfd564a6b', N'1793941775420', N'1793941775523', NULL, N'996925674525716', N'available', N'2026-10-16T04:47:49.985', 20061000, N'demo_backfill', N'demo_migration', 0),
        (N'249da44e-a507-4dfa-b9c0-2be685e40e2a', N'1793941775425', N'1793941775572', NULL, N'993029979006044', N'available', N'2026-10-16T04:47:49.985', 12006000, N'demo_backfill', N'demo_migration', 0),
        (N'2509edb8-4fc9-41ba-8a39-1507edc05049', N'1793941775425', N'1793941775574', NULL, N'996790383040567', N'available', N'2026-10-16T04:47:49.985', 11828000, N'demo_backfill', N'demo_migration', 0),
        (N'25208ebb-100a-4185-9124-94d5971a451b', N'1793941775419', N'1793941775514', NULL, N'993255474048781', N'available', N'2026-10-16T04:47:49.985', 27081000, N'demo_backfill', N'demo_migration', 0),
        (N'2544a6ac-3294-4342-bbfb-294c4d22fad7', N'1793941775419', N'1793941775512', NULL, N'999673795677845', N'available', N'2026-10-16T04:47:49.985', 21319000, N'demo_backfill', N'demo_migration', 0),
        (N'2a0f58c7-a162-48cf-adb2-231d58336462', N'1793941775424', N'1793941775560', NULL, N'991621699608356', N'available', N'2026-10-16T04:47:49.985', 17812000, N'demo_backfill', N'demo_migration', 0),
        (N'2a1c7a19-fd1e-43d9-b960-a38113b00c44', N'1793941775424', N'1793941775563', NULL, N'996324451892624', N'available', N'2026-10-16T04:47:49.985', 17893000, N'demo_backfill', N'demo_migration', 0),
        (N'2a5ce588-afc5-4b4e-aa7f-bcf867c81be0', N'1793941775424', N'1793941775566', NULL, N'992694990454662', N'available', N'2026-10-16T04:47:49.985', 19675000, N'demo_backfill', N'demo_migration', 0),
        (N'2b07869a-425f-4424-9d05-0184340640e4', N'1793941775417', N'1793941775494', NULL, N'996635431319994', N'available', N'2026-10-16T04:47:49.985', 35509000, N'demo_backfill', N'demo_migration', 0),
        (N'2b3756b5-e942-4063-956c-b70d3c56a9be', N'1793941775417', N'1793941775489', NULL, N'995701764281473', N'sold', N'2026-10-16T04:47:49.985', 30091000, N'demo_backfill', N'demo_migration', 0),
        (N'2bdee1d9-f15b-41a6-8dc4-aa90ccd506db', N'1793941775416', N'1793941775477', NULL, N'991278771665612', N'sold', N'2026-10-16T04:47:49.985', 31532000, N'demo_backfill', N'demo_migration', 0),
        (N'2d61db3b-37d6-4ab7-8599-ef5e14c6f0fc', N'1793941775422', N'1793941775536', NULL, N'995383086151690', N'sold', N'2026-10-16T04:47:49.985', 25192000, N'demo_backfill', N'demo_migration', 0),
        (N'2f6c87ee-736d-4a36-a722-73ed106a6d4e', N'1793941775419', N'1793941775513', NULL, N'999885820321898', N'available', N'2026-10-16T04:47:49.985', 21577000, N'demo_backfill', N'demo_migration', 0),
        (N'324e2f48-3a18-454f-8313-6acf9522431a', N'1793941775420', N'1793941775518', NULL, N'990718482674248', N'available', N'2026-10-16T04:47:49.985', 15741000, N'demo_backfill', N'demo_migration', 0),
        (N'339227d0-57ce-44ec-9013-0bf57e505cfa', N'1793941775424', N'1793941775571', NULL, N'992326870497418', N'available', N'2026-10-16T04:47:49.985', 22348000, N'demo_backfill', N'demo_migration', 0),
        (N'343ca5c3-fe9b-42a9-8d22-64088e14abfb', N'1793941775419', N'1793941775517', NULL, N'999890925596931', N'available', N'2026-10-16T04:47:49.985', 27167000, N'demo_backfill', N'demo_migration', 0),
        (N'36562046-9506-4ed3-b206-cd0ab28c43d0', N'1793941775425', N'1793941775573', NULL, N'991164739947575', N'available', N'2026-10-16T04:47:49.985', 11739000, N'demo_backfill', N'demo_migration', 0),
        (N'36746342-70cf-4f94-bdb0-e66e7faedb99', N'1793941775424', N'1793941775562', NULL, N'990489938224554', N'available', N'2026-10-16T04:47:49.985', 17650000, N'demo_backfill', N'demo_migration', 0),
        (N'37f7823f-fd4f-4465-ae97-eb0909024568', N'1793941775418', N'1793941775501', NULL, N'997059144710358', N'available', N'2026-10-16T04:47:49.985', 28239000, N'demo_backfill', N'demo_migration', 0),
        (N'381b7c62-6f12-4d48-bdf1-dca361ea89dd', N'1793941775425', N'1793941775573', NULL, N'992635411675757', N'available', N'2026-10-16T04:47:49.985', 11739000, N'demo_backfill', N'demo_migration', 0),
        (N'38c52b82-f90f-44b3-9be7-16444cc79ade', N'1793941775425', N'1793941775578', NULL, N'995121512093130', N'available', N'2026-10-16T04:47:49.985', 14498000, N'demo_backfill', N'demo_migration', 0),
        (N'3a9fb1ee-0e54-44fa-8c12-86007effd6a5', N'1793941775424', N'1793941775560', NULL, N'990435369008529', N'retired', NULL, NULL, NULL, N'demo_order_backfill', 1),
        (N'3ca8dce8-1a01-4c76-822e-8e6af08f3a1e', N'1793941775421', N'1793941775524', NULL, N'998257364327734', N'available', N'2026-10-16T04:47:49.985', 33142000, N'demo_backfill', N'demo_migration', 0),
        (N'3e924864-c440-4b43-bcf3-aa3941b5a5b5', N'1793941775423', N'1793941775548', NULL, N'995425356988861', N'available', N'2026-10-16T04:47:49.985', 19992000, N'demo_backfill', N'demo_migration', 0),
        (N'3e957a7c-817c-4f4e-bb17-a6ea47c22489', N'1793941775416', N'1793941775488', NULL, N'998020411424601', N'available', N'2026-10-16T04:47:49.985', 52365000, N'demo_backfill', N'demo_migration', 0),
        (N'3eb91337-27f1-4ad4-954f-b8d88f412964', N'1793941775417', N'1793941775497', NULL, N'998653915784532', N'available', N'2026-10-16T04:47:49.985', 41099000, N'demo_backfill', N'demo_migration', 0),
        (N'3f5b2952-0f2a-4672-abaa-50b4b9725a5b', N'1793941775418', N'1793941775498', NULL, N'990866003081938', N'available', N'2026-10-16T04:47:49.985', 28151000, N'demo_backfill', N'demo_migration', 0),
        (N'3f9bcaf5-2a2b-4745-9346-20b7a468418d', N'1793941775423', N'1793941775551', NULL, N'991566792239445', N'available', N'2026-10-16T04:47:49.985', 20072000, N'demo_backfill', N'demo_migration', 0),
        (N'3fa3ac61-1348-47ac-af4f-d60a87a082bc', N'1793941775421', N'1793941775528', NULL, N'997714317467372', N'available', N'2026-10-16T04:47:49.985', 29742000, N'demo_backfill', N'demo_migration', 0),
        (N'41848be6-0752-46a1-a4dc-4ccd4b8e1f8b', N'1793941775422', N'1793941775542', NULL, N'990212122953592', N'available', N'2026-10-16T04:47:49.985', 28804000, N'demo_backfill', N'demo_migration', 0),
        (N'42040d63-bf5f-4811-a922-9b536ae727a5', N'1793941775418', N'1793941775499', NULL, N'996502513765694', N'available', N'2026-10-16T04:47:49.985', 27887000, N'demo_backfill', N'demo_migration', 0),
        (N'44379dc6-5bd0-450f-9107-7ea97bdb6a1e', N'1793941775418', N'1793941775501', NULL, N'996527012506539', N'available', N'2026-10-16T04:47:49.985', 28239000, N'demo_backfill', N'demo_migration', 0),
        (N'45552a8b-512f-42bc-8ac2-fdf2128b41be', N'1793941775416', N'1793941775478', NULL, N'990910887635912', N'available', N'2026-10-16T04:47:49.985', 31283000, N'demo_backfill', N'demo_migration', 0),
        (N'45d8bc57-5ead-4b30-b7e9-91dbd57c37ec', N'1793941775420', N'1793941775522', NULL, N'992039191297413', N'available', N'2026-10-16T04:47:49.985', 19971000, N'demo_backfill', N'demo_migration', 0),
        (N'46478931-1cae-4206-9935-c494a4215082', N'1793941775422', N'1793941775547', NULL, N'991223973734931', N'available', N'2026-10-16T04:47:49.985', 33256000, N'demo_backfill', N'demo_migration', 0),
        (N'46b2ea74-d32f-431c-b376-309ea1349244', N'1793941775423', N'1793941775555', NULL, N'999454631030154', N'available', N'2026-10-16T04:47:49.985', 22872000, N'demo_backfill', N'demo_migration', 0),
        (N'47c24512-03d8-4ff1-ae46-45ea603ab4f8', N'1793941775419', N'1793941775517', NULL, N'996730213976309', N'available', N'2026-10-16T04:47:49.985', 27167000, N'demo_backfill', N'demo_migration', 0),
        (N'47e4ee64-c518-4588-9cd7-e22c2093613a', N'1793941775420', N'1793941775521', NULL, N'995771219692087', N'available', N'2026-10-16T04:47:49.985', 20241000, N'demo_backfill', N'demo_migration', 0),
        (N'487eae23-7993-42b9-8393-6b117814a15d', N'1793941775424', N'1793941775565', NULL, N'990595582828613', N'available', N'2026-10-16T04:47:49.985', 19594000, N'demo_backfill', N'demo_migration', 0),
        (N'493d9a8a-b5d6-4d75-8e2f-205e6753cbf2', N'1793941775420', N'1793941775520', NULL, N'998501974390628', N'available', N'2026-10-16T04:47:49.985', 15561000, N'demo_backfill', N'demo_migration', 0),
        (N'49465c20-0c28-472d-ac65-b2459fe606b5', N'1793941775424', N'1793941775562', NULL, N'999703975545049', N'available', N'2026-10-16T04:47:49.985', 17650000, N'demo_backfill', N'demo_migration', 0),
        (N'49dd3eac-734c-40bd-a6ee-c90a0182eb5f', N'1793941775419', N'1793941775511', NULL, N'998381000189959', N'available', N'2026-10-16T04:47:49.985', 21233000, N'demo_backfill', N'demo_migration', 0),
        (N'4a08d9b7-7760-495b-b3cb-a6f75df0a79d', N'1793941775417', N'1793941775489', NULL, N'999328907635369', N'sold', N'2026-10-16T04:47:49.985', 30091000, N'demo_backfill', N'demo_migration', 0),
        (N'4b55754e-ee30-484f-82f4-0a1b306faf00', N'1793941775417', N'1793941775492', NULL, N'997184572149562', N'available', N'2026-10-16T04:47:49.985', 35681000, N'demo_backfill', N'demo_migration', 0),
        (N'4d592ed6-4375-422b-9c94-a45b163497eb', N'1793941775417', N'1793941775495', NULL, N'994641383450664', N'available', N'2026-10-16T04:47:49.985', 41271000, N'demo_backfill', N'demo_migration', 0),
        (N'50780c2c-b571-42ea-a92c-5e29d653ad68', N'1793941775422', N'1793941775544', NULL, N'990991877124661', N'available', N'2026-10-16T04:47:49.985', 33172000, N'demo_backfill', N'demo_migration', 0),
        (N'5103dbeb-34f9-499e-88c4-88ec096f0781', N'1793941775422', N'1793941775537', NULL, N'995859788916480', N'available', N'2026-10-16T04:47:49.985', 24940000, N'demo_backfill', N'demo_migration', 0),
        (N'5129b1b8-0fad-4960-8cf2-9352d4ef7ac1', N'1793941775422', N'1793941775536', NULL, N'997662636591788', N'available', N'2026-10-16T04:47:49.985', 25192000, N'demo_backfill', N'demo_migration', 0),
        (N'52d3eb41-a098-49c7-8d24-38d6e7371b1c', N'1793941775419', N'1793941775514', NULL, N'994426776157526', N'available', N'2026-10-16T04:47:49.985', 27081000, N'demo_backfill', N'demo_migration', 0),
        (N'541d2dff-0823-441f-ae12-f3a10bc349cd', N'1793941775421', N'1793941775530', NULL, N'996035258465105', N'available', N'2026-10-16T04:47:49.985', 29572000, N'demo_backfill', N'demo_migration', 0),
        (N'5501734b-5ca1-4404-8c68-4cedf7b64320', N'1793941775423', N'1793941775550', NULL, N'995154144257716', N'available', N'2026-10-16T04:47:49.985', 19832000, N'demo_backfill', N'demo_migration', 0),
        (N'581bd2e5-22e5-4d15-a3e4-8f1369a012d9', N'1793941775424', N'1793941775564', NULL, N'996148509773977', N'available', N'2026-10-16T04:47:49.985', 19837000, N'demo_backfill', N'demo_migration', 0),
        (N'58fcd1ba-6ddf-409e-9d08-58146f6aafcf', N'1793941775423', N'1793941775559', NULL, N'994346634625367', N'available', N'2026-10-16T04:47:49.985', 26072000, N'demo_backfill', N'demo_migration', 0),
        (N'59aa0245-8f7b-4a81-8b19-f5bd12c4dbca', N'1793941775421', N'1793941775524', NULL, N'991848090096747', N'sold', N'2026-10-16T04:47:49.985', 33142000, N'demo_backfill', N'demo_migration', 0),
        (N'5ab2d340-4b85-463e-b727-f536336aa32f', N'1793941775425', N'1793941775572', NULL, N'994478391431018', N'available', N'2026-10-16T04:47:49.985', 12006000, N'demo_backfill', N'demo_migration', 0),
        (N'5c2c5bd9-33d6-49f5-8545-05f385f627f8', N'1793941775423', N'1793941775552', NULL, N'992962776323132', N'available', N'2026-10-16T04:47:49.985', 22792000, N'demo_backfill', N'demo_migration', 0),
        (N'5c535051-095c-490e-adf1-873e910ad2b5', N'1793941775420', N'1793941775523', NULL, N'994217781686280', N'available', N'2026-10-16T04:47:49.985', 20061000, N'demo_backfill', N'demo_migration', 0),
        (N'5c61dcca-4606-42af-81b0-435e39bf76d2', N'1793941775425', N'1793941775572', NULL, N'990034226620988', N'available', N'2026-10-16T04:47:49.985', 12006000, N'demo_backfill', N'demo_migration', 0),
        (N'5fcaad8e-eb55-4e92-acda-99d1dd248518', N'1793941775424', N'1793941775568', NULL, N'997567601900635', N'available', N'2026-10-16T04:47:49.985', 22267000, N'demo_backfill', N'demo_migration', 0),
        (N'5fd359b6-b584-4db8-a91a-45654614fac6', N'1793941775424', N'1793941775567', NULL, N'991704541087894', N'available', N'2026-10-16T04:47:49.985', 19918000, N'demo_backfill', N'demo_migration', 0),
        (N'60a20c24-bce1-47f6-9bf7-89d6971abea1', N'1793941775425', N'1793941775577', NULL, N'995956351524426', N'available', N'2026-10-16T04:47:49.985', 14409000, N'demo_backfill', N'demo_migration', 0),
        (N'61804435-0a74-4a06-b671-6bbc27085ee7', N'1793941775418', N'1793941775506', NULL, N'996563713525346', N'available', N'2026-10-16T04:47:49.985', 40911000, N'demo_backfill', N'demo_migration', 0),
        (N'61baeedf-c581-4c20-a022-83657e1eec33', N'1793941775418', N'1793941775498', NULL, N'990238014537938', N'available', N'2026-10-16T04:47:49.985', 28151000, N'demo_backfill', N'demo_migration', 0),
        (N'61d30f99-494d-4d55-a769-a3c986bff5e2', N'1793941775419', N'1793941775513', NULL, N'992380956798033', N'available', N'2026-10-16T04:47:49.985', 21577000, N'demo_backfill', N'demo_migration', 0),
        (N'621c0df7-1e53-47ce-acb6-43a21ad16f9c', N'1793941775419', N'1793941775510', NULL, N'996209292670091', N'available', N'2026-10-16T04:47:49.985', 21491000, N'demo_backfill', N'demo_migration', 0),
        (N'623ca39b-5815-4786-a3ef-30272af8eab6', N'1793941775420', N'1793941775523', NULL, N'996645822986269', N'available', N'2026-10-16T04:47:49.985', 20061000, N'demo_backfill', N'demo_migration', 0);

    INSERT dbo.[Device](
        [DeviceId],
        [ProductId],
        [VariantId],
        [ReceiptLineId],
        [IMEI],
        [Status],
        [ReceivedAt],
        [PurchaseCost],
        [CostSource],
        [Origin],
        [HistoricalOnly]
    )
    VALUES
        (N'63062b4c-7943-4209-a3a7-d69a88c963a8', N'1793941775422', N'1793941775538', NULL, N'996555602285347', N'available', N'2026-10-16T04:47:49.985', 25024000, N'demo_backfill', N'demo_migration', 0),
        (N'6599e92e-feca-48f5-8293-fa455eb515ec', N'1793941775422', N'1793941775543', NULL, N'995246846757637', N'available', N'2026-10-16T04:47:49.985', 29056000, N'demo_backfill', N'demo_migration', 0),
        (N'66db8cc0-6425-466b-a4d5-e582d4c94ae4', N'1793941775418', N'1793941775508', NULL, N'999919392873331', N'available', N'2026-10-16T04:47:49.985', 40735000, N'demo_backfill', N'demo_migration', 0),
        (N'6768b3ff-f2a6-4d1b-89c6-0f6f7b274be7', N'1793941775420', N'1793941775521', NULL, N'993360301073661', N'available', N'2026-10-16T04:47:49.985', 20241000, N'demo_backfill', N'demo_migration', 0),
        (N'6a2b1766-6795-4316-8c31-2472edc00b4f', N'1793941775420', N'1793941775521', NULL, N'993457967509374', N'available', N'2026-10-16T04:47:49.985', 20241000, N'demo_backfill', N'demo_migration', 0),
        (N'6b669840-2eac-4327-beab-1e1234165868', N'1793941775416', N'1793941775483', NULL, N'994048634923624', N'available', N'2026-10-16T04:47:49.985', 42571000, N'demo_backfill', N'demo_migration', 0),
        (N'6b78aac0-8e26-4080-8ce0-68b98920bddd', N'1793941775417', N'1793941775489', NULL, N'993031248431052', N'retired', NULL, NULL, NULL, N'demo_order_backfill', 1),
        (N'6cde6783-c212-4abe-b34a-d412dca56ef0', N'1793941775424', N'1793941775565', NULL, N'995165324339215', N'available', N'2026-10-16T04:47:49.985', 19594000, N'demo_backfill', N'demo_migration', 0),
        (N'6d60a4cd-3c7f-4f0f-80b1-630ad2394f60', N'1793941775416', N'1793941775484', NULL, N'994142027187960', N'available', N'2026-10-16T04:47:49.985', 42322000, N'demo_backfill', N'demo_migration', 0),
        (N'7005eb1a-3eed-4d37-8f59-41a0bd50602d', N'1793941775422', N'1793941775536', NULL, N'995890244217486', N'retired', NULL, NULL, NULL, N'demo_order_backfill', 1),
        (N'7102ad25-563d-406d-ab32-5baee06445ac', N'1793941775420', N'1793941775519', NULL, N'994375753900681', N'available', N'2026-10-16T04:47:49.985', 15471000, N'demo_backfill', N'demo_migration', 0),
        (N'752b8c88-1a66-4f82-a1ab-827f1166bad2', N'1793941775417', N'1793941775492', NULL, N'994353757825923', N'available', N'2026-10-16T04:47:49.985', 35681000, N'demo_backfill', N'demo_migration', 0),
        (N'763f5bc1-0993-479d-b1ff-9b616a2dcce3', N'1793941775423', N'1793941775549', NULL, N'995216986188992', N'available', N'2026-10-16T04:47:49.985', 19752000, N'demo_backfill', N'demo_migration', 0),
        (N'766142b5-6506-496d-8ee5-b66109953c76', N'1793941775416', N'1793941775478', NULL, N'999014809511326', N'available', N'2026-10-16T04:47:49.985', 31283000, N'demo_backfill', N'demo_migration', 0),
        (N'76ee80f1-3abe-4cf6-97da-5e486e5f7fe9', N'1793941775422', N'1793941775546', NULL, N'991591685785270', N'available', N'2026-10-16T04:47:49.985', 33004000, N'demo_backfill', N'demo_migration', 0),
        (N'793a2ed6-9ae3-4a3a-8b56-377337d504a7', N'1793941775425', N'1793941775575', NULL, N'995934797120042', N'available', N'2026-10-16T04:47:49.985', 12095000, N'demo_backfill', N'demo_migration', 0),
        (N'79b9923d-8f5b-4e6f-98d7-837123c15284', N'1793941775424', N'1793941775560', NULL, N'991251394864888', N'retired', NULL, NULL, NULL, N'demo_order_backfill', 1),
        (N'7aab2d03-f55b-4e92-93cf-5ce1f9623549', N'1793941775422', N'1793941775536', NULL, N'998688217451695', N'sold', N'2026-10-16T04:47:49.985', 25192000, N'demo_backfill', N'demo_migration', 0),
        (N'7d205371-4e7a-4bbb-a78f-feeb2fdc4244', N'1793941775425', N'1793941775575', NULL, N'997864592547925', N'available', N'2026-10-16T04:47:49.985', 12095000, N'demo_backfill', N'demo_migration', 0),
        (N'7d62ac60-db61-42ea-a91e-a1da05f8d162', N'1793941775419', N'1793941775510', NULL, N'993397968053842', N'available', N'2026-10-16T04:47:49.985', 21491000, N'demo_backfill', N'demo_migration', 0),
        (N'7e38134a-0241-41d5-afc7-280f8abe158d', N'1793941775417', N'1793941775494', NULL, N'993444555349371', N'available', N'2026-10-16T04:47:49.985', 35509000, N'demo_backfill', N'demo_migration', 0),
        (N'7ebd3311-f9e5-407c-bf5b-e142d2aa667d', N'1793941775423', N'1793941775554', NULL, N'999789512881344', N'available', N'2026-10-16T04:47:49.985', 22632000, N'demo_backfill', N'demo_migration', 0),
        (N'800016dc-02a0-487a-a4f0-562d91c053c1', N'1793941775418', N'1793941775505', NULL, N'991572400762976', N'available', N'2026-10-16T04:47:49.985', 33959000, N'demo_backfill', N'demo_migration', 0),
        (N'815df6df-19be-4d0b-a35b-95286680d65d', N'1793941775418', N'1793941775502', NULL, N'996376770048288', N'available', N'2026-10-16T04:47:49.985', 33871000, N'demo_backfill', N'demo_migration', 0),
        (N'82adc917-6b69-4390-8c52-33fdb71266b1', N'1793941775416', N'1793941775479', NULL, N'997687645172775', N'sold', N'2026-10-16T04:47:49.985', 31366000, N'demo_backfill', N'demo_migration', 0),
        (N'82e7e94a-7aef-4b30-bdcf-505ad286fe71', N'1793941775423', N'1793941775553', NULL, N'996902752307200', N'available', N'2026-10-16T04:47:49.985', 22552000, N'demo_backfill', N'demo_migration', 0),
        (N'84f0814f-ffaf-4fc0-a537-04716fb019e1', N'1793941775420', N'1793941775522', NULL, N'994877293896246', N'available', N'2026-10-16T04:47:49.985', 19971000, N'demo_backfill', N'demo_migration', 0),
        (N'855fb552-8448-448b-a6cb-2ff9d47de8f8', N'1793941775420', N'1793941775523', NULL, N'999767491390560', N'available', N'2026-10-16T04:47:49.985', 20061000, N'demo_backfill', N'demo_migration', 0),
        (N'87202572-5d48-4afc-8aad-928357574e71', N'1793941775423', N'1793941775548', NULL, N'997825169909343', N'available', N'2026-10-16T04:47:49.985', 19992000, N'demo_backfill', N'demo_migration', 0),
        (N'890395fc-0259-4f1e-b943-2f6d9c9d35b5', N'1793941775419', N'1793941775516', NULL, N'990425735660996', N'available', N'2026-10-16T04:47:49.985', 26909000, N'demo_backfill', N'demo_migration', 0),
        (N'89db6043-298a-4c57-b2d7-f78bf5962413', N'1793941775417', N'1793941775496', NULL, N'997431874917406', N'available', N'2026-10-16T04:47:49.985', 41013000, N'demo_backfill', N'demo_migration', 0),
        (N'8c58b09c-82d1-448b-ad0e-451a19846f88', N'1793941775425', N'1793941775576', NULL, N'992816450710776', N'available', N'2026-10-16T04:47:49.985', 14676000, N'demo_backfill', N'demo_migration', 0),
        (N'9009a4c5-9636-4f79-8d3d-658789af92d8', N'1793941775420', N'1793941775520', NULL, N'994445103201294', N'available', N'2026-10-16T04:47:49.985', 15561000, N'demo_backfill', N'demo_migration', 0),
        (N'90ff3ab1-2587-4ab0-b9da-d8bfc9162d9d', N'1793941775420', N'1793941775522', NULL, N'996882518903072', N'available', N'2026-10-16T04:47:49.985', 19971000, N'demo_backfill', N'demo_migration', 0),
        (N'917193d7-77e6-45c3-bb7c-42c789252f7d', N'1793941775416', N'1793941775477', NULL, N'994013789537983', N'sold', N'2026-10-16T04:47:49.985', 31532000, N'demo_backfill', N'demo_migration', 0),
        (N'922544f2-f383-4f21-94b5-9da78e5ae8c8', N'1793941775416', N'1793941775477', NULL, N'990270356057530', N'available', N'2026-10-23T04:30:06.237', 31532000, N'demo_backfill', N'demo_generated', 0),
        (N'926a150e-b3bc-4fea-b011-6380135c4ff8', N'1793941775416', N'1793941775477', NULL, N'998647338012380', N'sold', N'2026-10-16T04:47:49.985', 31532000, N'demo_backfill', N'demo_migration', 0),
        (N'939c0132-cb5c-4e67-a608-fc53f4e1b8d8', N'1793941775420', N'1793941775519', NULL, N'990929648113803', N'available', N'2026-10-16T04:47:49.985', 15471000, N'demo_backfill', N'demo_migration', 0),
        (N'95acdec5-00de-4b1a-9355-2d9955f6faf6', N'1793941775419', N'1793941775516', NULL, N'993967052817771', N'available', N'2026-10-16T04:47:49.985', 26909000, N'demo_backfill', N'demo_migration', 0),
        (N'984d998e-7207-4980-99db-61fdde4dc071', N'1793941775417', N'1793941775489', NULL, N'999231284315185', N'available', N'2026-10-16T04:47:49.985', 30091000, N'demo_backfill', N'demo_migration', 0),
        (N'9857a1a3-bdf4-4fe0-8524-49cd3e750655', N'1793941775422', N'1793941775539', NULL, N'993232423256849', N'available', N'2026-10-16T04:47:49.985', 25276000, N'demo_backfill', N'demo_migration', 0),
        (N'988af2d3-2a70-4da5-9266-9ccf1e0d9fc0', N'1793941775421', N'1793941775527', NULL, N'994407232110614', N'available', N'2026-10-16T04:47:49.985', 33227000, N'demo_backfill', N'demo_migration', 0),
        (N'98bcf7f6-68cb-451c-a21a-c520b84b671e', N'1793941775425', N'1793941775575', NULL, N'992373019933119', N'available', N'2026-10-16T04:47:49.985', 12095000, N'demo_backfill', N'demo_migration', 0),
        (N'98c8defc-254b-452f-b14d-9caa14a297b6', N'1793941775416', N'1793941775479', NULL, N'990802411623912', N'available', N'2026-10-16T04:47:49.985', 31366000, N'demo_backfill', N'demo_migration', 0),
        (N'9b10fba0-2dd0-415a-a360-3fcd32a8071c', N'1793941775425', N'1793941775577', NULL, N'991266152636294', N'available', N'2026-10-16T04:47:49.985', 14409000, N'demo_backfill', N'demo_migration', 0),
        (N'9e37ce0e-6cda-404f-a95f-0e3fd4159f6b', N'1793941775424', N'1793941775568', NULL, N'990454105397096', N'available', N'2026-10-16T04:47:49.985', 22267000, N'demo_backfill', N'demo_migration', 0),
        (N'9ef17380-cf32-4e17-a7d7-53b5f96fe276', N'1793941775420', N'1793941775519', NULL, N'998713642279824', N'available', N'2026-10-16T04:47:49.985', 15471000, N'demo_backfill', N'demo_migration', 0),
        (N'a130c8ea-9506-4e61-b13a-d24f3a3ab363', N'1793941775419', N'1793941775510', NULL, N'996792520500974', N'available', N'2026-10-16T04:47:49.985', 21491000, N'demo_backfill', N'demo_migration', 0),
        (N'a1d53e8c-ba40-4858-a144-250f24892089', N'1793941775416', N'1793941775477', NULL, N'995516441121862', N'sold', N'2026-10-16T04:47:49.985', 31532000, N'demo_backfill', N'demo_migration', 0),
        (N'a37979a2-02c0-4923-a008-c652f5b361da', N'1793941775419', N'1793941775515', NULL, N'992087136968200', N'available', N'2026-10-16T04:47:49.985', 26823000, N'demo_backfill', N'demo_migration', 0),
        (N'a39da99a-3fc7-46b4-822b-5bd928ea5c1d', N'1793941775418', N'1793941775500', NULL, N'992037213963806', N'available', N'2026-10-16T04:47:49.985', 27975000, N'demo_backfill', N'demo_migration', 0),
        (N'a3ab8156-297d-4d25-9357-c6c53f9ed7d6', N'1793941775425', N'1793941775579', NULL, N'994824593481667', N'available', N'2026-10-16T04:47:49.985', 14765000, N'demo_backfill', N'demo_migration', 0),
        (N'a3dbaf7e-dd02-467c-ae6f-d5a757f22d0f', N'1793941775418', N'1793941775499', NULL, N'993220898062917', N'available', N'2026-10-16T04:47:49.985', 27887000, N'demo_backfill', N'demo_migration', 0),
        (N'a4af1515-9100-4035-ae1a-6e996591c68f', N'1793941775424', N'1793941775571', NULL, N'992449858469678', N'available', N'2026-10-16T04:47:49.985', 22348000, N'demo_backfill', N'demo_migration', 0),
        (N'a54bb517-ee3d-414d-9bdb-34d7107b0bf4', N'1793941775425', N'1793941775578', NULL, N'997233826424733', N'available', N'2026-10-16T04:47:49.985', 14498000, N'demo_backfill', N'demo_migration', 0),
        (N'a6390410-7503-43e8-8f52-e746025c0512', N'1793941775416', N'1793941775477', NULL, N'999363756310772', N'retired', NULL, NULL, NULL, N'demo_order_backfill', 1),
        (N'a68a2320-220a-40b7-9265-76e872b62f3f', N'1793941775416', N'1793941775477', NULL, N'995384062318410', N'retired', NULL, NULL, NULL, N'demo_order_backfill', 1),
        (N'a76f7e82-417f-4728-8c7e-85656d36b204', N'1793941775423', N'1793941775557', NULL, N'994331815434623', N'available', N'2026-10-16T04:47:49.985', 25752000, N'demo_backfill', N'demo_migration', 0),
        (N'a7a56602-c6ef-4925-911a-0bc41e80078a', N'1793941775419', N'1793941775512', NULL, N'995068176540064', N'available', N'2026-10-16T04:47:49.985', 21319000, N'demo_backfill', N'demo_migration', 0),
        (N'aa4f7ff8-a1a8-4969-8ed5-5bf0925d2a2d', N'1793941775425', N'1793941775574', NULL, N'999659075559985', N'available', N'2026-10-16T04:47:49.985', 11828000, N'demo_backfill', N'demo_migration', 0),
        (N'ae5920e6-3dab-4370-8c2b-2d4560b891b4', N'1793941775419', N'1793941775515', NULL, N'993485173310352', N'available', N'2026-10-16T04:47:49.985', 26823000, N'demo_backfill', N'demo_migration', 0),
        (N'b039deb0-ab67-439d-8127-e8145c75cbeb', N'1793941775416', N'1793941775486', NULL, N'999398106758015', N'available', N'2026-10-16T04:47:49.985', 52531000, N'demo_backfill', N'demo_migration', 0),
        (N'b1eab6dc-2eeb-4242-a465-5d093a26ab98', N'1793941775420', N'1793941775518', NULL, N'995354160530042', N'available', N'2026-10-16T04:47:49.985', 15741000, N'demo_backfill', N'demo_migration', 0),
        (N'b203ca21-092a-4a9e-b860-7c6dee7979e8', N'1793941775424', N'1793941775561', NULL, N'993572472012191', N'available', N'2026-10-16T04:47:49.985', 17569000, N'demo_backfill', N'demo_migration', 0),
        (N'b3a9a4eb-8958-4962-9515-0976c74a3c7a', N'1793941775424', N'1793941775569', NULL, N'994239569960265', N'available', N'2026-10-16T04:47:49.985', 22024000, N'demo_backfill', N'demo_migration', 0),
        (N'b4e27946-def6-4dbb-a555-b3bc359a16a8', N'1793941775422', N'1793941775545', NULL, N'995382541276100', N'available', N'2026-10-16T04:47:49.985', 32920000, N'demo_backfill', N'demo_migration', 0),
        (N'b65d653e-c19b-4f1c-abde-e4aecd729224', N'1793941775420', N'1793941775518', NULL, N'992577996744568', N'available', N'2026-10-16T04:47:49.985', 15741000, N'demo_backfill', N'demo_migration', 0),
        (N'b85c09dd-7956-4a9a-a27c-fe14f87052d3', N'1793941775420', N'1793941775518', NULL, N'990419670968910', N'available', N'2026-10-16T04:47:49.985', 15741000, N'demo_backfill', N'demo_migration', 0),
        (N'b97382d3-79c1-47f1-8129-845203214ec2', N'1793941775417', N'1793941775490', NULL, N'992093275089279', N'available', N'2026-10-16T04:47:49.985', 29833000, N'demo_backfill', N'demo_migration', 0),
        (N'b9b55834-42eb-47ce-a01e-da30092ff104', N'1793941775422', N'1793941775541', NULL, N'990125896108203', N'available', N'2026-10-16T04:47:49.985', 28720000, N'demo_backfill', N'demo_migration', 0),
        (N'ba888000-f815-4a0f-b41a-81b50422f408', N'1793941775425', N'1793941775577', NULL, N'992798453606245', N'available', N'2026-10-16T04:47:49.985', 14409000, N'demo_backfill', N'demo_migration', 0),
        (N'bdf3efed-6d2a-467c-a52d-7607a1ddc468', N'1793941775424', N'1793941775566', NULL, N'997899472634047', N'available', N'2026-10-16T04:47:49.985', 19675000, N'demo_backfill', N'demo_migration', 0),
        (N'be716dd8-4db7-4d24-8d06-d67ddeb8e226', N'1793941775419', N'1793941775512', NULL, N'996263806712311', N'available', N'2026-10-16T04:47:49.985', 21319000, N'demo_backfill', N'demo_migration', 0),
        (N'bff42469-f26b-4575-97eb-ba337efdd4eb', N'1793941775419', N'1793941775513', NULL, N'992132537289234', N'available', N'2026-10-16T04:47:49.985', 21577000, N'demo_backfill', N'demo_migration', 0),
        (N'c21f407c-9e0c-40e6-a5b4-65de243afdf2', N'1793941775417', N'1793941775493', NULL, N'997656282063985', N'available', N'2026-10-16T04:47:49.985', 35423000, N'demo_backfill', N'demo_migration', 0),
        (N'c465b3c9-ee20-42a4-b2f1-73df3d4b7bfa', N'1793941775418', N'1793941775504', NULL, N'994799654536700', N'available', N'2026-10-16T04:47:49.985', 33695000, N'demo_backfill', N'demo_migration', 0),
        (N'c605f431-54da-4e65-b460-7db36d4af026', N'1793941775424', N'1793941775570', NULL, N'992693500001203', N'available', N'2026-10-16T04:47:49.985', 22105000, N'demo_backfill', N'demo_migration', 0),
        (N'c68783b4-9346-4497-9d8e-b57f8d998762', N'1793941775425', N'1793941775575', NULL, N'991371259888283', N'available', N'2026-10-16T04:47:49.985', 12095000, N'demo_backfill', N'demo_migration', 0),
        (N'c697d774-5ed0-49c3-81cc-5e43f605ec24', N'1793941775425', N'1793941775574', NULL, N'994669392445110', N'available', N'2026-10-16T04:47:49.985', 11828000, N'demo_backfill', N'demo_migration', 0),
        (N'c72dca0c-1034-4aac-9c60-2985a973f182', N'1793941775416', N'1793941775485', NULL, N'991486004005718', N'available', N'2026-10-16T04:47:49.985', 42405000, N'demo_backfill', N'demo_migration', 0),
        (N'c76a8fb5-9f6d-42c7-a292-a573b2ecb21e', N'1793941775416', N'1793941775477', NULL, N'990699164708191', N'available', N'2026-10-23T04:30:06.237', 31532000, N'demo_backfill', N'demo_generated', 0),
        (N'cab68860-3fdb-4aff-a60d-39c49711c7c8', N'1793941775423', N'1793941775550', NULL, N'991347192745301', N'available', N'2026-10-16T04:47:49.985', 19832000, N'demo_backfill', N'demo_migration', 0),
        (N'cb7f6b8c-9fc3-4d1b-9bde-8ec57afa7c12', N'1793941775421', N'1793941775526', NULL, N'998136347387660', N'available', N'2026-10-16T04:47:49.985', 32972000, N'demo_backfill', N'demo_migration', 0),
        (N'cbc31ec9-6083-4316-b545-1724705d2917', N'1793941775416', N'1793941775477', NULL, N'999653637619312', N'sold', N'2026-10-16T04:47:49.985', 31532000, N'demo_backfill', N'demo_migration', 0),
        (N'cc22718d-6be5-4f99-ab23-4f1a1116bffa', N'1793941775424', N'1793941775560', NULL, N'993425662545308', N'sold', N'2026-10-16T04:47:49.985', 17812000, N'demo_backfill', N'demo_migration', 0),
        (N'cd780d9b-48d0-4bf5-9e68-04d9d7de5a5b', N'1793941775420', N'1793941775521', NULL, N'992053465788650', N'available', N'2026-10-16T04:47:49.985', 20241000, N'demo_backfill', N'demo_migration', 0),
        (N'd0339793-3462-4113-ba4c-09c6df5187d7', N'1793941775418', N'1793941775503', NULL, N'997049471364341', N'available', N'2026-10-16T04:47:49.985', 33607000, N'demo_backfill', N'demo_migration', 0),
        (N'd26357f5-6e0a-46ab-94b7-cec8a988cb2d', N'1793941775421', N'1793941775525', NULL, N'993986813114930', N'available', N'2026-10-16T04:47:49.985', 32887000, N'demo_backfill', N'demo_migration', 0),
        (N'd269815a-1d72-4c33-bb6b-c9aabe7f3cc2', N'1793941775425', N'1793941775578', NULL, N'997064605088468', N'available', N'2026-10-16T04:47:49.985', 14498000, N'demo_backfill', N'demo_migration', 0),
        (N'd26a73ed-1ca4-4dd5-bc81-4de3983f10f1', N'1793941775424', N'1793941775570', NULL, N'996553803903628', N'available', N'2026-10-16T04:47:49.985', 22105000, N'demo_backfill', N'demo_migration', 0),
        (N'd41bfa36-458d-4496-8a46-b7a6c54d8d4a', N'1793941775425', N'1793941775572', NULL, N'999779942463706', N'available', N'2026-10-16T04:47:49.985', 12006000, N'demo_backfill', N'demo_migration', 0),
        (N'd438dfa4-4246-424d-bd58-a699cfc8ee66', N'1793941775421', N'1793941775531', NULL, N'995989244381936', N'available', N'2026-10-16T04:47:49.985', 29827000, N'demo_backfill', N'demo_migration', 0),
        (N'dab73198-c9b9-4656-b9dc-c4bd79bb0276', N'1793941775422', N'1793941775540', NULL, N'990095952463745', N'available', N'2026-10-16T04:47:49.985', 28972000, N'demo_backfill', N'demo_migration', 0),
        (N'db5270e4-aa08-4409-b69b-16328f9feed2', N'1793941775424', N'1793941775561', NULL, N'999409670280664', N'available', N'2026-10-16T04:47:49.985', 17569000, N'demo_backfill', N'demo_migration', 0),
        (N'dc1e9352-68f0-4c6d-ba0d-c0d56a919404', N'1793941775417', N'1793941775490', NULL, N'991100459253356', N'available', N'2026-10-16T04:47:49.985', 29833000, N'demo_backfill', N'demo_migration', 0),
        (N'dcdb9daa-a923-45fc-aaff-77d386aa08c7', N'1793941775417', N'1793941775489', NULL, N'993731507790706', N'sold', N'2026-10-16T04:47:49.985', 30091000, N'demo_backfill', N'demo_migration', 0),
        (N'dd4ee96d-242c-46a2-819d-4b388b71dcf6', N'1793941775416', N'1793941775482', NULL, N'996659077789880', N'available', N'2026-10-16T04:47:49.985', 36595000, N'demo_backfill', N'demo_migration', 0),
        (N'ddc35991-dda4-43db-95c0-6d6979498e09', N'1793941775416', N'1793941775487', NULL, N'999886308883763', N'available', N'2026-10-16T04:47:49.985', 52282000, N'demo_backfill', N'demo_migration', 0),
        (N'df6868ec-7109-4ff9-8764-86b17905298f', N'1793941775417', N'1793941775497', NULL, N'998852501708612', N'available', N'2026-10-16T04:47:49.985', 41099000, N'demo_backfill', N'demo_migration', 0),
        (N'e01aeaa6-a3b1-4e68-9384-a1d1226ed958', N'1793941775422', N'1793941775536', NULL, N'991911451533805', N'sold', N'2026-10-16T04:47:49.985', 25192000, N'demo_backfill', N'demo_migration', 0);

    INSERT dbo.[Device](
        [DeviceId],
        [ProductId],
        [VariantId],
        [ReceiptLineId],
        [IMEI],
        [Status],
        [ReceivedAt],
        [PurchaseCost],
        [CostSource],
        [Origin],
        [HistoricalOnly]
    )
    VALUES
        (N'e0434894-5222-4a16-b289-4283e9fb5b8e', N'1793941775416', N'1793941775481', NULL, N'994155119225134', N'available', N'2026-10-16T04:47:49.985', 36512000, N'demo_backfill', N'demo_migration', 0),
        (N'e09516b3-2ee1-425d-aa13-541cfee7598c', N'1793941775418', N'1793941775502', NULL, N'995292128072014', N'available', N'2026-10-16T04:47:49.985', 33871000, N'demo_backfill', N'demo_migration', 0),
        (N'e1254c71-d33c-463e-a03a-9a0b0f47096d', N'1793941775421', N'1793941775529', NULL, N'997027336003593', N'available', N'2026-10-16T04:47:49.985', 29487000, N'demo_backfill', N'demo_migration', 0),
        (N'e3c52725-5095-4847-af5d-3adc45a79cd4', N'1793941775418', N'1793941775500', NULL, N'996336543285377', N'available', N'2026-10-16T04:47:49.985', 27975000, N'demo_backfill', N'demo_migration', 0),
        (N'e40738e0-0755-428b-a474-51d3de610bd5', N'1793941775416', N'1793941775483', NULL, N'997131867679118', N'retired', NULL, NULL, NULL, N'demo_order_backfill', 1),
        (N'e75f2479-974a-4f24-9000-d217a7a993d1', N'1793941775425', N'1793941775576', NULL, N'999570393923748', N'available', N'2026-10-16T04:47:49.985', 14676000, N'demo_backfill', N'demo_migration', 0),
        (N'eaef790e-c134-4ae7-9b2c-7deeb5ea9240', N'1793941775416', N'1793941775477', NULL, N'996855624828417', N'sold', N'2026-10-16T04:47:49.985', 31532000, N'demo_backfill', N'demo_migration', 0),
        (N'eb90289e-b1fc-495d-8bd2-7489d778d578', N'1793941775417', N'1793941775491', NULL, N'997543012051466', N'available', N'2026-10-16T04:47:49.985', 29919000, N'demo_backfill', N'demo_migration', 0),
        (N'ebbf8935-3a8c-4a82-9d07-366921c47977', N'1793941775419', N'1793941775515', NULL, N'992940486868265', N'available', N'2026-10-16T04:47:49.985', 26823000, N'demo_backfill', N'demo_migration', 0),
        (N'edbc7c06-0a95-4579-9866-a4b8e94e6aa9', N'1793941775417', N'1793941775493', NULL, N'993511069568769', N'available', N'2026-10-16T04:47:49.985', 35423000, N'demo_backfill', N'demo_migration', 0),
        (N'ee5a2dd9-0623-4ca3-b0f9-468a226fc7dc', N'1793941775419', N'1793941775510', NULL, N'990872182512453', N'available', N'2026-10-16T04:47:49.985', 21491000, N'demo_backfill', N'demo_migration', 0),
        (N'eeaf9f7b-2e6c-4b46-9981-4bd869123714', N'1793941775424', N'1793941775567', NULL, N'995030533424606', N'available', N'2026-10-16T04:47:49.985', 19918000, N'demo_backfill', N'demo_migration', 0),
        (N'f0dda007-10e2-431f-8794-3513fb7da9b7', N'1793941775416', N'1793941775477', NULL, N'998871880690597', N'sold', N'2026-10-16T04:47:49.985', 31532000, N'demo_backfill', N'demo_migration', 0),
        (N'f1d8b425-fe3a-4eaa-a218-374cd6cefb95', N'1793941775424', N'1793941775569', NULL, N'992530023544816', N'available', N'2026-10-16T04:47:49.985', 22024000, N'demo_backfill', N'demo_migration', 0),
        (N'f5356daf-b8b9-4f8d-a0f9-2aa840f1c88f', N'1793941775425', N'1793941775579', NULL, N'991024554903469', N'available', N'2026-10-16T04:47:49.985', 14765000, N'demo_backfill', N'demo_migration', 0),
        (N'f91591e4-44e7-461f-965f-f1e0d018ca27', N'1793941775417', N'1793941775495', NULL, N'991009278571502', N'available', N'2026-10-16T04:47:49.985', 41271000, N'demo_backfill', N'demo_migration', 0),
        (N'f972b29a-3767-4d2f-9f14-36aa2f90c9a1', N'1793941775422', N'1793941775536', NULL, N'992196836549747', N'retired', NULL, NULL, NULL, N'demo_order_backfill', 1),
        (N'fb9f1eac-f57b-4cb3-b10c-533d51d8020b', N'1793941775424', N'1793941775563', NULL, N'990580550946092', N'available', N'2026-10-16T04:47:49.985', 17893000, N'demo_backfill', N'demo_migration', 0),
        (N'fc0eb93e-ae0f-4f33-955d-3c6c09ae7a38', N'1793941775422', N'1793941775536', NULL, N'999474733817811', N'retired', NULL, NULL, NULL, N'demo_order_backfill', 1),
        (N'fd22503d-cf94-43d3-909f-ae540dd0f194', N'1793941775418', N'1793941775507', NULL, N'995506671771320', N'available', N'2026-10-16T04:47:49.985', 40647000, N'demo_backfill', N'demo_migration', 0),
        (N'fe5fc508-a6bc-452d-a6d0-83972464affa', N'1793941775425', N'1793941775579', NULL, N'998461664001292', N'available', N'2026-10-16T04:47:49.985', 14765000, N'demo_backfill', N'demo_migration', 0),
        (N'fe7961b4-b0d1-45c0-9b62-794cd1e02584', N'1793941775419', N'1793941775511', NULL, N'994777110090215', N'available', N'2026-10-16T04:47:49.985', 21233000, N'demo_backfill', N'demo_migration', 0);

    INSERT dbo.[SalesOrder](
        [OrderId],
        [CustomerId],
        [Status],
        [PaymentMethod],
        [PaymentStatus],
        [DiscountAmount],
        [CreatedAt],
        [ConfirmedAt],
        [ShippedAt],
        [DeliveredAt],
        [CompletedAt],
        [PaidAt],
        [IsImported]
    )
    VALUES
        (N'1779866549570', N'1779866309897', N'completed', N'COD', N'paid', NULL, N'2026-05-27T00:00:00.000', NULL, NULL, NULL, NULL, NULL, 1),
        (N'1779871952235', N'1779866309897', N'completed', N'COD', N'paid', 2999000, N'2026-05-27T00:00:00.000', NULL, NULL, NULL, NULL, N'2026-10-23T05:01:00.103', 1),
        (N'1779873886644', N'1779866309897', N'completed', N'COD', N'paid', 2999000, N'2026-05-27T00:00:00.000', NULL, NULL, NULL, NULL, N'2026-10-23T05:01:00.103', 1),
        (N'1780249802172', N'1779866309897', N'completed', N'COD', N'paid', 0, N'2026-06-01T00:00:00.000', NULL, NULL, NULL, NULL, N'2026-10-23T05:01:00.103', 1),
        (N'1780249971008', N'1779866309897', N'cancelled', N'COD', N'unpaid', 0, N'2026-06-01T00:00:00.000', NULL, NULL, NULL, NULL, NULL, 1),
        (N'1780362875548', N'1779866309897', N'completed', N'COD', N'paid', 0, N'2026-06-02T00:00:00.000', NULL, NULL, NULL, NULL, N'2026-10-23T05:01:00.103', 1),
        (N'1780363831434', N'1779866309897', N'cancelled', N'COD', N'unpaid', 10000000, N'2026-06-02T00:00:00.000', NULL, NULL, NULL, NULL, NULL, 1),
        (N'1780363915913', N'1779866309897', N'completed', N'COD', N'paid', 0, N'2026-06-02T00:00:00.000', NULL, NULL, NULL, NULL, N'2026-10-23T05:01:00.103', 1),
        (N'1780364108004', N'1779866309897', N'cancelled', N'COD', N'unpaid', 0, N'2026-06-02T00:00:00.000', NULL, NULL, NULL, NULL, NULL, 1),
        (N'1780367464595', N'1779866309897', N'cancelled', N'COD', N'unpaid', 0, N'2026-06-02T00:00:00.000', NULL, NULL, NULL, NULL, NULL, 1),
        (N'1780367486461', N'1779866309897', N'cancelled', N'COD', N'unpaid', 0, N'2026-06-02T00:00:00.000', NULL, NULL, NULL, NULL, NULL, 1),
        (N'1780367638373', N'1779866309897', N'completed', N'COD', N'paid', 0, N'2026-06-02T00:00:00.000', NULL, NULL, N'2026-02-05T17:00:00.000', N'2026-02-05T17:00:00.000', N'2026-10-23T05:01:00.103', 1),
        (N'1780368939054', N'1779866309897', N'completed', N'COD', N'paid', 0, N'2026-06-02T00:00:00.000', NULL, NULL, N'2026-02-05T17:00:00.000', N'2026-02-05T17:00:00.000', N'2026-02-05T17:00:00.000', 1),
        (N'1780369022089', N'1779866309897', N'delivered', N'BANK', N'paid', 0, N'2026-06-02T00:00:00.000', NULL, NULL, N'2026-02-05T17:00:00.000', NULL, N'2026-02-05T17:00:00.000', 1),
        (N'1780408034698', N'1779866309897', N'completed', N'COD', N'paid', 0, N'2026-06-02T00:00:00.000', NULL, NULL, N'2026-02-05T17:00:00.000', N'2026-02-05T17:00:00.000', N'2026-02-05T17:00:00.000', 1),
        (N'1781163710473', N'1779866309897', N'completed', N'COD', N'paid', 0, N'2026-06-11T00:00:00.000', NULL, NULL, N'2026-11-05T17:00:00.000', N'2026-11-05T17:00:00.000', N'2026-11-05T17:00:00.000', 1),
        (N'1792224140811', N'1779866309897', N'completed', N'COD', N'paid', 0, N'2026-10-17T08:02:20.811', NULL, NULL, N'2026-10-17T08:14:44.426', N'2026-10-17T08:14:52.426', N'2026-10-17T08:14:52.426', 1),
        (N'1792227690651', N'1779866309897', N'completed', N'COD', N'paid', 0, N'2026-10-17T09:01:30.651', NULL, NULL, N'2026-10-17T09:02:34.594', N'2026-10-17T09:02:48.051', N'2026-10-17T09:02:48.051', 1),
        (N'1792730645935', N'1779866309897', N'completed', N'COD', N'paid', 0, N'2026-10-23T04:44:05.935', NULL, NULL, N'2026-10-23T04:44:31.415', N'2026-10-23T04:45:01.933', N'2026-10-23T04:45:01.933', 1),
        (N'1792730961451', N'1779866309897', N'cancelled', N'COD', N'unpaid', 0, N'2026-10-23T04:49:21.451', NULL, NULL, NULL, NULL, NULL, 1),
        (N'1792730997126', N'1779866309897', N'completed', N'BANK', N'paid', 0, N'2026-10-23T04:49:57.126', NULL, NULL, N'2026-10-23T04:50:09.293', N'2026-10-23T04:50:24.381', N'2026-10-23T04:50:41.174', 1),
        (N'1794544586141', N'1779866309897', N'completed', N'BANK', N'paid', 0, N'2026-11-13T04:36:26.140', N'2026-11-13T04:37:01.869', N'2026-11-13T04:37:09.165', N'2026-11-13T04:37:10.520', N'2026-11-13T04:37:27.630', N'2026-11-13T04:36:58.921', 1);

    INSERT dbo.[OrderLine](
        [OrderLineId],
        [OrderId],
        [ProductId],
        [VariantId],
        [Quantity],
        [UnitPriceAtOrder],
        [WarrantyMonthsAtOrder]
    )
    VALUES
        (N'732f55a7-d383-4f4a-aa72-36e90997b7e1', N'1779866549570', N'1793941775424', N'1793941775560', 1, 21990000, 12),
        (N'f3832016-7acb-4f81-b375-819ef3a49f4f', N'1779871952235', N'1793941775422', N'1793941775536', 1, 29990000, 12),
        (N'4810dd6f-2947-4b93-a80a-0cc39b005138', N'1779873886644', N'1793941775422', N'1793941775536', 1, 29990000, 12),
        (N'c00ed09d-5fce-49a0-9dee-f093ee46ce4b', N'1780249802172', N'1793941775422', N'1793941775536', 1, 29990000, 12),
        (N'9b6b8a33-7d0a-4483-833d-6b51e62e0597', N'1780249971008', N'1793941775424', N'1793941775560', 1, 21990000, NULL),
        (N'5ad0d8f1-59de-4784-9460-efb08d1340c8', N'1780362875548', N'1793941775416', N'1793941775477', 1, 37990000, 12),
        (N'636b5f50-053a-4e01-b246-4a5caa60786f', N'1780362875548', N'1793941775421', N'1793941775524', 1, 38990000, 12),
        (N'40ff3ebc-676e-4e90-a8d0-9f5721f97094', N'1780362875548', N'1793941775422', N'1793941775536', 1, 29990000, 12),
        (N'b68b56e3-8e3a-42eb-9c35-2d2dad15f13b', N'1780363831434', N'1793941775416', N'1793941775477', 1, 37990000, NULL),
        (N'52ba35f0-1b53-4661-a851-083de9167f94', N'1780363831434', N'1793941775417', N'1793941775489', 1, 34990000, NULL),
        (N'bb357473-a5ea-4c62-87dd-aefe904412e8', N'1780363915913', N'1793941775416', N'1793941775477', 1, 37990000, 12),
        (N'8706a4ee-415e-4d50-a801-590155efd9b1', N'1780363915913', N'1793941775417', N'1793941775489', 1, 34990000, 12),
        (N'82ffd534-92ba-489f-9281-2918ca1bfacd', N'1780364108004', N'1793941775416', N'1793941775477', 1, 37990000, NULL),
        (N'944c82bf-c6ec-4db8-82ae-8d9ec51ff45d', N'1780367464595', N'1793941775417', N'1793941775489', 1, 34990000, NULL),
        (N'edfcf0a6-9fb1-433b-aa70-26474c31148f', N'1780367464595', N'1793941775422', N'1793941775536', 1, 29990000, NULL),
        (N'656ce162-31b7-41aa-81d8-91c62add5b38', N'1780367486461', N'1793941775416', N'1793941775477', 1, 37990000, NULL),
        (N'270188e1-731e-4743-a32e-ab2eca512baf', N'1780367638373', N'1793941775416', N'1793941775477', 1, 37990000, 12),
        (N'82309d73-7d7b-4496-82bb-468885065d37', N'1780368939054', N'1793941775417', N'1793941775489', 1, 34990000, 12),
        (N'bf5c3d1d-3d14-40ba-bcaa-059093b2ec60', N'1780369022089', N'1793941775416', N'1793941775477', 1, 37990000, 12),
        (N'48426a84-0d55-4f0d-acbf-561eed1d9d2d', N'1780408034698', N'1793941775416', N'1793941775477', 1, 37990000, 12),
        (N'5bd5c8db-bf87-4cdb-85b3-d6b3eec55ba5', N'1781163710473', N'1793941775422', N'1793941775536', 1, 29990000, 12),
        (N'04584912-5dbf-46e0-be9a-7422d6bffcf7', N'1792224140811', N'1793941775422', N'1793941775536', 1, 29990000, 12),
        (N'2174f1fa-9d8d-4adc-9698-a6c45c5c87b6', N'1792227690651', N'1793941775416', N'1793941775477', 1, 37990000, 12),
        (N'd61803cf-85c5-4d09-a5d6-b841f8845263', N'1792730645935', N'1793941775416', N'1793941775477', 1, 37990000, 12),
        (N'4db8176d-2578-45df-b740-900ed7b6e0cb', N'1792730961451', N'1793941775422', N'1793941775536', 1, 29990000, 12),
        (N'32a9dbd0-d517-46b8-bdfc-7d87fc29ab20', N'1792730997126', N'1793941775417', N'1793941775489', 1, 34990000, 12),
        (N'3458ff71-01b0-4cef-bbf1-982943e05fe3', N'1794544586141', N'1793941775416', N'1793941775479', 1, 34990000, 12);

    INSERT dbo.[DeviceAllocation](
        [AllocationId],
        [OrderLineId],
        [DeviceId],
        [IsCurrent],
        [Evidence],
        [AllocatedAt],
        [CostSnapshot],
        [CostSnapshotSource]
    )
    VALUES
        (N'34522c6f-a8cd-5ff3-8d1e-cc44b8c49764', N'732f55a7-d383-4f4a-aa72-36e90997b7e1', N'cc22718d-6be5-4f99-ab23-4f1a1116bffa', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 17812000, N'demo_backfill'),
        (N'3c3fef2e-a9de-5180-83ea-5589999b4291', N'f3832016-7acb-4f81-b375-819ef3a49f4f', N'027c6fee-760c-4e8e-a5b4-a1cd2139dd34', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 25192000, N'demo_backfill'),
        (N'0b1316b3-24c1-5955-8640-988ad893e283', N'4810dd6f-2947-4b93-a80a-0cc39b005138', N'1e1c9039-f6a3-4e48-b359-e32ff256d088', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 25192000, N'demo_backfill'),
        (N'bb5231dc-5044-5b7a-88db-bd503f2adb33', N'c00ed09d-5fce-49a0-9dee-f093ee46ce4b', N'e01aeaa6-a3b1-4e68-9384-a1d1226ed958', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 25192000, N'demo_backfill'),
        (N'df4a11f3-4ebb-5d19-8676-e168dc9bb9d9', N'9b6b8a33-7d0a-4483-833d-6b51e62e0597', N'1fbe46d8-d01a-4354-85b3-c38ba4ac7b23', 0, N'historical_backfill', NULL, NULL, NULL),
        (N'6f5feaa4-53e3-5fb2-890c-24f432c4999d', N'5ad0d8f1-59de-4784-9460-efb08d1340c8', N'917193d7-77e6-45c3-bb7c-42c789252f7d', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 31532000, N'demo_backfill'),
        (N'6adeda9f-fd06-5288-87fb-4ca8a43c577b', N'636b5f50-053a-4e01-b246-4a5caa60786f', N'59aa0245-8f7b-4a81-8b19-f5bd12c4dbca', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 33142000, N'demo_backfill'),
        (N'addf0307-e37b-514f-8af7-379b3bf9eee2', N'40ff3ebc-676e-4e90-a8d0-9f5721f97094', N'2d61db3b-37d6-4ab7-8599-ef5e14c6f0fc', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 25192000, N'demo_backfill'),
        (N'5e6a7fd5-a770-58ae-8262-6519e8acea2b', N'b68b56e3-8e3a-42eb-9c35-2d2dad15f13b', N'a6390410-7503-43e8-8f52-e746025c0512', 0, N'historical_backfill', NULL, NULL, NULL),
        (N'f2381e29-f45e-5b28-8dd2-ccd39b09a8ab', N'52ba35f0-1b53-4661-a851-083de9167f94', N'19a00c56-7b97-483b-a314-746b7d3db77b', 0, N'historical_backfill', NULL, NULL, NULL),
        (N'8e93b19c-8b67-5e11-8630-b3021c1eb282', N'bb357473-a5ea-4c62-87dd-aefe904412e8', N'2bdee1d9-f15b-41a6-8dc4-aa90ccd506db', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 31532000, N'demo_backfill'),
        (N'be86ce1c-811f-53dd-8597-f36789bfe151', N'8706a4ee-415e-4d50-a801-590155efd9b1', N'dcdb9daa-a923-45fc-aaff-77d386aa08c7', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 30091000, N'demo_backfill'),
        (N'caa310af-0f12-51c0-8e06-42af7e571c4c', N'82ffd534-92ba-489f-9281-2918ca1bfacd', N'a68a2320-220a-40b7-9265-76e872b62f3f', 0, N'historical_backfill', NULL, NULL, NULL),
        (N'5b18938d-5e31-5497-8938-0c95896142bc', N'944c82bf-c6ec-4db8-82ae-8d9ec51ff45d', N'6b78aac0-8e26-4080-8ce0-68b98920bddd', 0, N'historical_backfill', NULL, NULL, NULL),
        (N'1d64ae24-5ee3-52c9-8320-649884e3bb80', N'edfcf0a6-9fb1-433b-aa70-26474c31148f', N'7005eb1a-3eed-4d37-8f59-41a0bd50602d', 0, N'historical_backfill', NULL, NULL, NULL),
        (N'8fd48635-2c10-5fae-832b-99d32c367b97', N'656ce162-31b7-41aa-81d8-91c62add5b38', N'07fbf751-9789-48af-b5a5-c0d12ec5c765', 0, N'historical_backfill', NULL, NULL, NULL),
        (N'bfdbbc95-3466-5ed4-80fe-228a774402bc', N'270188e1-731e-4743-a32e-ab2eca512baf', N'eaef790e-c134-4ae7-9b2c-7deeb5ea9240', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 31532000, N'demo_backfill'),
        (N'09ebac9d-955f-5033-813e-33fc18ed4e58', N'82309d73-7d7b-4496-82bb-468885065d37', N'4a08d9b7-7760-495b-b3cb-a6f75df0a79d', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 30091000, N'demo_backfill'),
        (N'b09bdf40-3091-5584-836d-286bd3ae06c2', N'bf5c3d1d-3d14-40ba-bcaa-059093b2ec60', N'f0dda007-10e2-431f-8794-3513fb7da9b7', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 31532000, N'demo_backfill'),
        (N'86e2a0ca-b00f-5ca7-88f8-245e83364c89', N'48426a84-0d55-4f0d-acbf-561eed1d9d2d', N'a1d53e8c-ba40-4858-a144-250f24892089', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 31532000, N'demo_backfill'),
        (N'b8c0569d-f5f9-5381-845d-ed02913ceae0', N'5bd5c8db-bf87-4cdb-85b3-d6b3eec55ba5', N'7aab2d03-f55b-4e92-93cf-5ce1f9623549', 1, N'shipped_snapshot', N'2026-10-16T04:47:49.985', 25192000, N'demo_backfill'),
        (N'59ca1e54-3d2f-571b-83a1-0900f3a611ab', N'04584912-5dbf-46e0-be9a-7422d6bffcf7', N'03c497b1-1528-4de0-987d-d68d9ddca10f', 1, N'shipped_snapshot', N'2026-10-17T08:14:41.618', 25192000, N'demo_backfill'),
        (N'104f1f99-fbb5-525a-8ee8-dc7e929f9660', N'2174f1fa-9d8d-4adc-9698-a6c45c5c87b6', N'926a150e-b3bc-4fea-b011-6380135c4ff8', 1, N'shipped_snapshot', N'2026-10-17T09:01:43.018', 31532000, N'demo_backfill'),
        (N'fd095610-8083-5a23-8a19-0905171d21ae', N'd61803cf-85c5-4d09-a5d6-b841f8845263', N'cbc31ec9-6083-4316-b545-1724705d2917', 1, N'shipped_snapshot', N'2026-10-23T04:44:27.536', 31532000, N'demo_backfill'),
        (N'06190313-518a-5ed3-85f8-017a168f594e', N'4db8176d-2578-45df-b740-900ed7b6e0cb', N'fc0eb93e-ae0f-4f33-955d-3c6c09ae7a38', 0, N'historical_backfill', NULL, NULL, NULL),
        (N'07184dee-2a20-5d74-886c-b1ef4734732a', N'32a9dbd0-d517-46b8-bdfc-7d87fc29ab20', N'2b3756b5-e942-4063-956c-b70d3c56a9be', 1, N'shipped_snapshot', N'2026-10-23T04:50:03.458', 30091000, N'demo_backfill'),
        (N'b02e3838-b96f-5254-844e-9bd897f9eb3c', N'3458ff71-01b0-4cef-bbf1-982943e05fe3', N'82adc917-6b69-4390-8c52-33fdb71266b1', 1, N'shipped_snapshot', N'2026-11-13T04:37:01.869', 31366000, N'demo_backfill');

    INSERT dbo.[Warranty](
        [WarrantyId],
        [AllocationId],
        [StartedAt],
        [ExpiresAt],
        [Status],
        [DateEstimated]
    )
    VALUES
        (N'1793941775455', N'34522c6f-a8cd-5ff3-8d1e-cc44b8c49764', N'2026-05-27T00:00:00.000', N'2027-05-27T00:00:00.000', N'issued', 1),
        (N'1793941775456', N'3c3fef2e-a9de-5180-83ea-5589999b4291', N'2026-05-27T00:00:00.000', N'2027-05-27T00:00:00.000', N'issued', 1),
        (N'1793941775459', N'0b1316b3-24c1-5955-8640-988ad893e283', N'2026-05-27T00:00:00.000', N'2027-05-27T00:00:00.000', N'issued', 1),
        (N'1793941775460', N'bb5231dc-5044-5b7a-88db-bd503f2adb33', N'2026-06-01T00:00:00.000', N'2027-06-01T00:00:00.000', N'issued', 1),
        (N'1793941775461', N'6f5feaa4-53e3-5fb2-890c-24f432c4999d', N'2026-06-02T00:00:00.000', N'2027-06-02T00:00:00.000', N'issued', 1),
        (N'1793941775462', N'6adeda9f-fd06-5288-87fb-4ca8a43c577b', N'2026-06-02T00:00:00.000', N'2027-06-02T00:00:00.000', N'issued', 1),
        (N'1793941775463', N'addf0307-e37b-514f-8af7-379b3bf9eee2', N'2026-06-02T00:00:00.000', N'2027-06-02T00:00:00.000', N'issued', 1),
        (N'1793941775464', N'8e93b19c-8b67-5e11-8630-b3021c1eb282', N'2026-06-02T00:00:00.000', N'2027-06-02T00:00:00.000', N'issued', 1),
        (N'1793941775465', N'be86ce1c-811f-53dd-8597-f36789bfe151', N'2026-06-02T00:00:00.000', N'2027-06-02T00:00:00.000', N'issued', 1),
        (N'1793941775466', N'bfdbbc95-3466-5ed4-80fe-228a774402bc', N'2026-06-02T00:00:00.000', N'2027-06-02T00:00:00.000', N'issued', 0),
        (N'1793941775467', N'09ebac9d-955f-5033-813e-33fc18ed4e58', N'2026-06-02T00:00:00.000', N'2027-06-02T00:00:00.000', N'issued', 0),
        (N'1793941775468', N'b09bdf40-3091-5584-836d-286bd3ae06c2', N'2026-06-02T00:00:00.000', N'2027-06-02T00:00:00.000', N'issued', 0),
        (N'1793941775469', N'86e2a0ca-b00f-5ca7-88f8-245e83364c89', N'2026-06-02T00:00:00.000', N'2027-06-02T00:00:00.000', N'issued', 0),
        (N'1793941775470', N'b8c0569d-f5f9-5381-845d-ed02913ceae0', N'2026-06-11T00:00:00.000', N'2027-06-11T00:00:00.000', N'issued', 0),
        (N'1793941775471', N'59ca1e54-3d2f-571b-83a1-0900f3a611ab', N'2026-10-17T08:14:44.426', N'2027-10-17T08:14:44.426', N'issued', 0),
        (N'1793941775472', N'104f1f99-fbb5-525a-8ee8-dc7e929f9660', N'2026-10-17T09:02:34.594', N'2027-10-17T09:02:34.594', N'issued', 0),
        (N'1793941775473', N'fd095610-8083-5a23-8a19-0905171d21ae', N'2026-10-23T04:44:31.415', N'2027-10-23T04:44:31.415', N'issued', 0),
        (N'1793941775475', N'07184dee-2a20-5d74-886c-b1ef4734732a', N'2026-10-23T04:50:09.293', N'2027-10-23T04:50:09.293', N'issued', 0),
        (N'1794544630521', N'b02e3838-b96f-5254-844e-9bd897f9eb3c', N'2026-11-13T04:37:10.520', N'2027-11-13T04:37:10.520', N'issued', 0);

    INSERT dbo.[WarrantyClaim](
        [ClaimId],
        [WarrantyId],
        [Status],
        [ReportedIssue],
        [ReceivedAt],
        [ReceivedBy]
    )
    VALUES
        (N'1793941775476', N'1793941775469', N'returned', NULL, N'2026-10-23T03:33:05.252', N'1793941775406');

    INSERT dbo.[WarrantyClaimHistory](
        [HistoryId],
        [ClaimId],
        [StepNumber],
        [Status],
        [OccurredAt],
        [ActorId],
        [Note]
    )
    VALUES
        (N'04aac385-48b1-54ca-8220-3205f1340b4b', N'1793941775476', 1, N'received', N'2026-10-23T03:33:05.252', N'1793941775406', NULL),
        (N'41ff1c2d-3704-58e5-8fc9-e7bdaf66bddb', N'1793941775476', 2, N'inspecting', N'2026-10-23T03:33:19.006', N'1793941775406', NULL),
        (N'8e9156aa-a8d2-5443-8d1f-f229059f0869', N'1793941775476', 3, N'repairing', N'2026-10-23T03:33:27.821', N'1793941775406', NULL),
        (N'ed5c5f3a-ce8c-5657-8365-bb70ce1ec4bc', N'1793941775476', 4, N'ready', N'2026-10-23T03:33:33.503', N'1793941775406', NULL),
        (N'0912f7d7-fab7-50a6-8cf6-fdaa62255a32', N'1793941775476', 5, N'returned', N'2026-10-23T03:33:37.461', N'1793941775406', NULL);

    ENABLE TRIGGER dbo.tr_OrderRules
        ON dbo.SalesOrder;

    ENABLE TRIGGER dbo.tr_AllocationRules
        ON dbo.DeviceAllocation;

    ENABLE TRIGGER dbo.tr_WarrantyClaimRules
        ON dbo.WarrantyClaim;

    IF EXISTS(
        SELECT 1
        FROM dbo.Variant v
        WHERE dbo.fn_AvailableStock(v.ProductId, v.VariantId) < 0
    )
        THROW 51403, N'Nguon bi am ton.', 1;

    IF EXISTS(
        SELECT 1
        FROM dbo.DeviceAllocation a
        JOIN dbo.Device d ON d.DeviceId = a.DeviceId
        JOIN dbo.OrderLine l ON l.OrderLineId = a.OrderLineId
        WHERE d.ProductId <> l.ProductId
            OR d.VariantId <> l.VariantId
    )
        THROW 51404, N'Sai quan he may/dong don.', 1;

    COMMIT;

    PRINT 'PASS: source seed imported; all 3 business triggers enabled.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK;

    THROW;
END CATCH;
GO


-- ============================================================
-- PHẦN: 07_queries.sql
-- ============================================================

-- ============================================================
-- CÁC TRUY VẤN MINH HỌA
-- ============================================================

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

-- 1. Danh mục nguồn và tồn theo SKU; phân biệt đúng RAM, dung lượng và màu.
SELECT p.ProductId,
    p.Name,
    v.VariantId,
    v.Color,
    v.RamGB,
    v.StorageGB,
    v.SalePrice,
    v.IsActive,
    dbo.fn_AvailableStock(v.ProductId, v.VariantId) ReadyToSell
FROM dbo.Product p
JOIN dbo.Variant v ON v.ProductId = p.ProductId
ORDER BY p.Name, v.RamGB, v.StorageGB, v.Color;

-- 2. Đơn hàng: giữ giá đã chốt và giảm giá nguồn; ngày NULL không được thay bằng ngày tự dựng.
SELECT o.OrderId,
    o.CustomerId,
    o.Status,
    o.PaymentMethod,
    o.PaymentStatus,
    dbo.fn_OrderTotal(o.OrderId) Total,
    o.DiscountAmount,
    o.CompletedAt,
    CASE
        WHEN o.Status = 'completed'
                AND o.CompletedAt IS NULL THEN N'Thieu moc nguon; khong tinh doanh thu theo ky'
        ELSE N'Co moc hoac chua hoan thanh'
    END DateNote
FROM dbo.SalesOrder o
ORDER BY o.OrderId;

-- 3. Tra một IMEI hoặc để NULL xem mọi máy; giữ mọi lần bán và phần bổ sung lịch sử.
DECLARE @IMEI VARCHAR(15) = NULL;

SELECT d.DeviceId,
    d.IMEI,
    d.Status,
    d.Origin,
    d.HistoricalOnly,
    p.Name,
    v.Color,
    v.RamGB,
    v.StorageGB,
    o.OrderId,
    a.IsCurrent,
    a.Evidence,
    a.CostSnapshot,
    a.CostSnapshotSource,
    w.WarrantyId,
    w.StartedAt,
    w.ExpiresAt,
    dbo.fn_IsWarrantyValid(w.WarrantyId, SYSUTCDATETIME()) WarrantyValidNow
FROM dbo.Device d
JOIN dbo.Variant v ON v.ProductId = d.ProductId
    AND v.VariantId = d.VariantId
JOIN dbo.Product p ON p.ProductId = d.ProductId
LEFT JOIN dbo.DeviceAllocation a ON a.DeviceId = d.DeviceId
LEFT JOIN dbo.OrderLine l ON l.OrderLineId = a.OrderLineId
LEFT JOIN dbo.SalesOrder o ON o.OrderId = l.OrderId
LEFT JOIN dbo.Warranty w ON w.AllocationId = a.AllocationId
WHERE @IMEI IS NULL
    OR d.IMEI = @IMEI
ORDER BY d.IMEI, o.OrderId;

-- 4. Phiếu và lịch sử sửa chữa; nội dung nguồn NULL là đã lược bỏ thông tin riêng tư.
SELECT c.ClaimId,
    c.WarrantyId,
    c.Status CurrentStatus,
    h.StepNumber,
    h.Status StepStatus,
    h.OccurredAt,
    h.ActorId,
    h.Note
FROM dbo.WarrantyClaim c
JOIN dbo.WarrantyClaimHistory h ON h.ClaimId = c.ClaimId
ORDER BY c.ClaimId, h.StepNumber;

-- 5. Doanh thu theo ngày Việt Nam: chỉ tính đơn completed có CompletedAt, loại đơn hủy.
SELECT CONVERT(date, DATEADD(hour, 7, CompletedAt)) VietnamDate,
    COUNT_BIG(*) Orders,
    SUM(dbo.fn_OrderTotal(OrderId)) Revenue
FROM dbo.SalesOrder
WHERE Status = 'completed'
    AND CompletedAt IS NOT NULL
GROUP BY CONVERT(date, DATEADD(hour, 7, CompletedAt))
ORDER BY VietnamDate;

-- 6. Kiểm kê các bảng, thủ tục, hàm, trigger và chỉ mục bổ sung.
SELECT name,
    type_desc
FROM sys.objects
WHERE schema_id = SCHEMA_ID('dbo')
    AND TYPE IN ('U', 'P', 'FN', 'TR')
ORDER BY TYPE, name;

SELECT OBJECT_NAME(object_id) TableName,
    name,
    is_unique,
    filter_definition
FROM sys.indexes
WHERE name IS NOT NULL
    AND is_primary_key = 0
    AND is_unique_constraint = 0
    AND OBJECT_SCHEMA_NAME(object_id) = 'dbo'
ORDER BY TableName, name;
GO
