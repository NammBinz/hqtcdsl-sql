-- ============================================================
-- KIỂM THỬ NGHIỆP VỤ TRÊN DATABASE THỬ RIÊNG
-- ============================================================

-- Kiểm thử có ghi dữ liệu: chỉ chạy trên database thử mới do tools/test-study.cjs tạo.
-- Chốt kiểm tra này ngăn ghi nếu mở nhầm file vào database bài học đang sử dụng.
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

IF DB_NAME() NOT LIKE 'TechMobile[_]SQLStudy[_]Test[_]%'
BEGIN
    RAISERROR(N'Chi chay file 06 qua tools/test-study.cjs tren database test rieng.', 16, 1);
    SET NOEXEC ON;
END;
GO

SET NOCOUNT ON;

DECLARE
    @admin CHAR(13) = (
        SELECT TOP(1) UserId
        FROM dbo.[User]
        WHERE Role = 'admin'
            AND IsActive = 1
    ),
    @customer CHAR(13) = (
        SELECT TOP(1) UserId
        FROM dbo.[User]
        WHERE Role = 'customer'
            AND IsActive = 1
    ),
    @p CHAR(13),
    @v CHAR(13),
    @imei VARCHAR(15),
    @d UNIQUEIDENTIFIER,
    @cost DECIMAL(18, 0),
    @caught BIT,
    @receipt CHAR(13),
    @order CHAR(13),
    @claim CHAR(13),
    @warranty CHAR(13),
    @n INT,
    @before INT,
    @stock BIGINT,
    @start DATETIME2(3),
    @end DATETIME2(3),
    @rows dbo.StockInput,
    @lines dbo.OrderInput;

IF @admin IS NULL
OR @customer IS NULL
    THROW 51500, N'Thieu actor tu nguon.', 1;

IF EXISTS(
    SELECT 1
    FROM dbo.Device
    WHERE HistoricalOnly = 1
        AND Status <> 'retired'
)
    THROW 51501, N'May lich su lot vao kho ban.', 1;

IF NOT EXISTS(
    SELECT 1
    FROM dbo.SalesOrder
    WHERE Status = 'completed'
        AND CompletedAt IS NULL
)
    THROW 51502, N'Khong giu duoc moc thieu cua nguon.', 1;

SELECT 'PASS 01: source provenance and missing legacy dates' TestResult;

-- Chỉ trong database thử sẽ xóa: bỏ một máy nguồn chưa phân bổ, rồi nhập lại đúng IMEI nguồn đó.
-- Dữ liệu mẫu bàn giao không thêm sản phẩm, IMEI hoặc phiếu nhập lịch sử tự dựng.
SELECT TOP(1) @d = d.DeviceId,
            @imei = d.IMEI,
            @p = d.ProductId,
            @v = d.VariantId,
            @cost = d.PurchaseCost
FROM dbo.Device d
JOIN dbo.Variant v ON v.ProductId = d.ProductId
    AND v.VariantId = d.VariantId
JOIN dbo.Product p ON p.ProductId = v.ProductId
WHERE d.Status = 'available'
    AND v.IsActive = 1
    AND p.IsActive = 1
    AND NOT EXISTS(
        SELECT 1
        FROM dbo.DeviceAllocation a
        WHERE a.DeviceId = d.DeviceId
    )
ORDER BY d.DeviceId;

IF @d IS NULL
    THROW 51503, N'Thieu may nguon cho fixture.', 1;

INSERT @rows(
    IMEI,
    ProductId,
    VariantId,
    UnitCost
)
VALUES
    (@imei, @p, @v, @cost);
SET @caught = 0;
SET @before = (
    SELECT COUNT(*)
    FROM dbo.PurchaseReceipt
);

BEGIN TRY
    EXEC dbo.usp_ReceiveStock
        @ActorId = @admin,
        @Rows = @rows,
        @ReceiptId = @receipt OUTPUT;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51205
        THROW;
    SET @caught = 1;
END CATCH;

IF @caught = 0
OR @receipt IS NOT NULL
OR (
    SELECT COUNT(*)
    FROM dbo.PurchaseReceipt
) <> @before
    THROW 51504, N'Trung IMEI van ghi phieu.', 1;

SELECT 'PASS 02: duplicate source IMEI rejected without receipt' TestResult;

DELETE dbo.Device
WHERE DeviceId = @d;
SET @before = (
    SELECT COUNT(*)
    FROM dbo.Device
);

EXEC(N'CREATE TRIGGER dbo.test_FailDevice ON dbo.Device AFTER INSERT AS THROW 51998,N''Injected fixture error after receipt writes'',1;');
SET @caught = 0;

BEGIN TRY
    EXEC dbo.usp_ReceiveStock
        @ActorId = @admin,
        @Rows = @rows,
        @ReceiptId = @receipt OUTPUT;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51998
        THROW;
    SET @caught = 1;
END CATCH;

DROP TRIGGER dbo.test_FailDevice;

IF @caught = 0
OR @receipt IS NOT NULL
OR @@TRANCOUNT <> 0
OR EXISTS(
    SELECT 1
    FROM dbo.PurchaseReceipt
)
OR EXISTS(
    SELECT 1
    FROM dbo.ReceiptLine
)
OR (
    SELECT COUNT(*)
    FROM dbo.Device
) <> @before
    THROW 51505, N'Khong rollback du 3 bang nhap kho.', 1;

SELECT 'PASS 03: late SQL error rolls back receipt, lines and devices' TestResult;

EXEC dbo.usp_ReceiveStock
    @ActorId = @admin,
    @Rows = @rows,
    @ReceiptId = @receipt OUTPUT;

IF @receipt IS NULL
OR NOT EXISTS(
    SELECT 1
    FROM dbo.Device
    WHERE IMEI = @imei
        AND ReceiptLineId IS NOT NULL
        AND Status = 'available'
)
    THROW 51506, N'Nhap kho that bai.', 1;

IF(
    SELECT COUNT(*)
    FROM dbo.ReceiptLine
    WHERE ReceiptId = @receipt
) <> 1
    THROW 51507, N'Sai chi tiet nhap.', 1;

SELECT 'PASS 04: receive source IMEI into an explicit new fixture receipt' TestResult;

SELECT TOP(1) @p = v.ProductId,
            @v = v.VariantId
FROM dbo.Variant v
JOIN dbo.Product p ON p.ProductId = v.ProductId
WHERE v.IsActive = 1
    AND p.IsActive = 1
    AND dbo.fn_AvailableStock(v.ProductId, v.VariantId) >= 2
ORDER BY v.ProductId, v.VariantId;

DELETE @lines;

INSERT @lines
VALUES
    (@p, @v, 2);

UPDATE dbo.[User]
    SET IsActive = 0
WHERE UserId = @customer;
SET @caught = 0;

BEGIN TRY
    EXEC dbo.usp_PlaceOrder
        @CustomerId = @customer,
        @Rows = @lines,
        @OrderId = @order OUTPUT;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51210
        THROW;
    SET @caught = 1;
END CATCH;

UPDATE dbo.[User]
    SET IsActive = 1
WHERE UserId = @customer;

IF @caught = 0
OR @order IS NOT NULL
    THROW 51508, N'Khach bi khoa van dat duoc.', 1;

SELECT 'PASS 05: blocked customer cannot order' TestResult;
SET @stock = dbo.fn_AvailableStock(@p, @v);

EXEC dbo.usp_PlaceOrder
    @CustomerId = @customer,
    @Rows = @lines,
    @OrderId = @order OUTPUT,
    @PaymentMethod = 'BANK';

IF dbo.fn_AvailableStock(@p, @v) <> @stock - 2
    THROW 51509, N'Dat hang khong giu ton.', 1;

DECLARE
    @total DECIMAL(18, 0) = dbo.fn_OrderTotal(@order),
    @price DECIMAL(18, 0);

SELECT @price = SalePrice
FROM dbo.Variant
WHERE ProductId = @p
    AND VariantId = @v;

UPDATE dbo.Variant
    SET SalePrice = SalePrice + 1000
WHERE ProductId = @p
    AND VariantId = @v;

IF dbo.fn_OrderTotal(@order) <> @total
    THROW 51510, N'Gia catalog thay gia don cu.', 1;

UPDATE dbo.Variant
    SET SalePrice = @price
WHERE ProductId = @p
    AND VariantId = @v;

SELECT 'PASS 06: pending holds and agreed order price' TestResult;

DECLARE
    @line UNIQUEIDENTIFIER = (
        SELECT OrderLineId
        FROM dbo.OrderLine
        WHERE OrderId = @order
    ),
    @good UNIQUEIDENTIFIER,
    @bad UNIQUEIDENTIFIER;

SELECT TOP(1) @good = DeviceId
FROM dbo.Device
WHERE ProductId = @p
    AND VariantId = @v
    AND Status = 'available';

SELECT TOP(1) @bad = DeviceId
FROM dbo.Device
WHERE Status = 'available'
    AND (ProductId <> @p
    OR VariantId <> @v);
SET @caught = 0;

BEGIN TRY
    INSERT dbo.DeviceAllocation(
        OrderLineId,
        DeviceId,
        AllocatedAt
    )
    VALUES
        (@line, @good, SYSUTCDATETIME()),
        (@line, @bad, SYSUTCDATETIME());
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51112
        THROW;
    SET @caught = 1;
END CATCH;

IF @caught = 0
OR EXISTS(
    SELECT 1
    FROM dbo.DeviceAllocation
    WHERE OrderLineId = @line
)
    THROW 51511, N'Trigger khong rollback multirow sai SKU.', 1;

SELECT 'PASS 07: multirow trigger rejects one wrong SKU atomically' TestResult;
SET @caught = 0;

BEGIN TRY
    EXEC dbo.usp_ShipOrder
        @ActorId = @admin,
        @OrderId = @order;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51220
        THROW;
    SET @caught = 1;
END CATCH;

IF @caught = 0
    THROW 51512, N'Bo qua confirmed van giao duoc.', 1;
SET @caught = 0;

BEGIN TRY
    EXEC dbo.usp_ConfirmOrder
        @ActorId = @customer,
        @OrderId = @order;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51202
        THROW;
    SET @caught = 1;
END CATCH;

IF @caught = 0
    THROW 51513, N'Khach tu xac nhan don.', 1;

DECLARE @expected TABLE(
    DeviceId UNIQUEIDENTIFIER PRIMARY KEY);

INSERT @expected
SELECT TOP(2) d.DeviceId
FROM dbo.Device d
WHERE d.ProductId = @p
    AND d.VariantId = @v
    AND d.Status = 'available'
    AND d.HistoricalOnly = 0
    AND NOT EXISTS(
        SELECT 1
        FROM dbo.DeviceAllocation a
        WHERE a.DeviceId = d.DeviceId
            AND a.IsCurrent = 1
    )
ORDER BY CASE WHEN ReceivedAt IS NULL THEN 1 ELSE 0 END, ReceivedAt, DeviceId;

EXEC dbo.usp_ConfirmOrder
    @ActorId = @admin,
    @OrderId = @order;

IF EXISTS(
    SELECT DeviceId
    FROM @expected
    EXCEPT
    SELECT DeviceId
    FROM dbo.DeviceAllocation
    WHERE OrderLineId = @line
)
OR dbo.fn_AvailableStock(@p, @v) <> @stock - 2
    THROW 51514, N'FIFO sai hoac tru ton lan hai.', 1;
SET @caught = 0;

BEGIN TRY
    EXEC dbo.usp_ConfirmOrder
        @ActorId = @admin,
        @OrderId = @order;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51220
        THROW;
    SET @caught = 1;
END CATCH;

IF @caught = 0
OR (
    SELECT COUNT(*)
    FROM dbo.DeviceAllocation
    WHERE OrderLineId = @line
) <> 2
    THROW 51515, N'Xac nhan lap nhan doi may.', 1;

SELECT 'PASS 08: actor, order steps, FIFO and repeat protection' TestResult;

EXEC dbo.usp_ShipOrder
    @ActorId = @admin,
    @OrderId = @order;

DECLARE @snap DECIMAL(18, 0) = (
    SELECT CostSnapshot
    FROM dbo.DeviceAllocation
    WHERE OrderLineId = @line
        AND DeviceId = @good
);

UPDATE dbo.Device
    SET PurchaseCost = COALESCE(PurchaseCost, 0) + 1000
WHERE DeviceId = @good;

IF EXISTS(
    SELECT 1
    FROM dbo.DeviceAllocation
    WHERE OrderLineId = @line
        AND DeviceId = @good
        AND ISNULL(CostSnapshot, - 1) <> ISNULL(@snap, - 1)
)
    THROW 51516, N'Gia von snapshot bi doi.', 1;

EXEC dbo.usp_DeliverOrder
    @ActorId = @admin,
    @OrderId = @order;

IF(
    SELECT COUNT(*)
    FROM dbo.Warranty w
    JOIN dbo.DeviceAllocation a ON a.AllocationId = w.AllocationId
    WHERE a.OrderLineId = @line
) <> 2
    THROW 51517, N'Giao 2 may khong cap du 2 bao hanh.', 1;
SET @caught = 0;

BEGIN TRY
    EXEC dbo.usp_CompleteOrder
        @CustomerId = @customer,
        @OrderId = @order;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51231
        THROW;
    SET @caught = 1;
END CATCH;

IF @caught = 0
OR NOT EXISTS(
    SELECT 1
    FROM dbo.SalesOrder
    WHERE OrderId = @order
        AND Status = 'delivered'
        AND PaymentStatus = 'unpaid'
)
    THROW 51518, N'BANK chua xac minh van hoan thanh.', 1;

EXEC dbo.usp_CompleteOrder
    @CustomerId = @customer,
    @OrderId = @order,
    @BankPaymentVerified = 1;

IF NOT EXISTS(
    SELECT 1
    FROM dbo.SalesOrder
    WHERE OrderId = @order
        AND Status = 'completed'
        AND PaymentStatus = 'paid'
        AND PaidAt IS NOT NULL
)
    THROW 51519, N'Khong hoan thanh BANK.', 1;

SELECT 'PASS 09: ship snapshot, per-device warranty, BANK verification and completion' TestResult;

SELECT TOP(1) @warranty = w.WarrantyId,
            @start = w.StartedAt,
            @end = w.ExpiresAt
FROM dbo.Warranty w
JOIN dbo.DeviceAllocation a ON a.AllocationId = w.AllocationId
WHERE a.OrderLineId = @line;

IF dbo.fn_IsWarrantyValid(@warranty, @start) <> 1
OR dbo.fn_IsWarrantyValid(@warranty, @end) <> 0
    THROW 51520, N'Sai bien ngay bao hanh.', 1;

EXEC dbo.usp_CreateWarrantyClaim
    @ActorId = @admin,
    @WarrantyId = @warranty,
    @Issue = N'Kiem thu tren ban sao du lieu',
    @ClaimId = @claim OUTPUT;

DECLARE @another CHAR(13);
SET @caught = 0;

BEGIN TRY
    EXEC dbo.usp_CreateWarrantyClaim
        @ActorId = @admin,
        @WarrantyId = @warranty,
        @Issue = N'Kiem thu trung phieu',
        @ClaimId = @another OUTPUT;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51242
        THROW;
    SET @caught = 1;
END CATCH;

IF @caught = 0
OR @another IS NOT NULL
    THROW 51521, N'Khong chan phieu dang mo trung.', 1;
SET @caught = 0;

BEGIN TRY
    EXEC dbo.usp_UpdateWarrantyClaim
        @ActorId = @admin,
        @ClaimId = @claim,
        @Status = 'returned',
        @Note = N'Sai buoc';
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51245
        THROW;
    SET @caught = 1;
END CATCH;

IF @caught = 0
    THROW 51522, N'Cho nhay buoc bao hanh.', 1;

SELECT 'PASS 10: warranty boundaries, duplicate open claim and step validation' TestResult;

EXEC(N'CREATE TRIGGER dbo.test_FailHistory ON dbo.WarrantyClaimHistory AFTER INSERT AS THROW 51997,N''Injected fixture history failure'',1;');
SET @caught = 0;

BEGIN TRY
    EXEC dbo.usp_UpdateWarrantyClaim
        @ActorId = @admin,
        @ClaimId = @claim,
        @Status = 'inspecting',
        @Note = N'Kiem thu rollback';
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51997
        THROW;
    SET @caught = 1;
END CATCH;

DROP TRIGGER dbo.test_FailHistory;

IF @caught = 0
OR NOT EXISTS(
    SELECT 1
    FROM dbo.WarrantyClaim
    WHERE ClaimId = @claim
        AND Status = 'received'
)
OR (
    SELECT COUNT(*)
    FROM dbo.WarrantyClaimHistory
    WHERE ClaimId = @claim
) <> 1
    THROW 51523, N'Loi ghi lich su khong rollback trang thai.', 1;

EXEC dbo.usp_UpdateWarrantyClaim
    @ActorId = @admin,
    @ClaimId = @claim,
    @Status = 'inspecting',
    @Note = N'Kiem tra';

EXEC dbo.usp_UpdateWarrantyClaim
    @ActorId = @admin,
    @ClaimId = @claim,
    @Status = 'repairing',
    @Note = N'Sua chua';

EXEC dbo.usp_UpdateWarrantyClaim
    @ActorId = @admin,
    @ClaimId = @claim,
    @Status = 'ready',
    @Note = N'San tra';

EXEC dbo.usp_UpdateWarrantyClaim
    @ActorId = @admin,
    @ClaimId = @claim,
    @Status = 'returned',
    @Note = N'Da tra';

IF(
    SELECT COUNT(*)
    FROM dbo.WarrantyClaimHistory
    WHERE ClaimId = @claim
) <> 5
    THROW 51524, N'Thieu lich su bao hanh.', 1;

SELECT 'PASS 11: claim/history atomic rollback and full repair lifecycle' TestResult;

-- Luồng COD dùng sản phẩm và khách hàng từ nguồn; không bổ sung danh mục giả.
DELETE @lines;

INSERT @lines
VALUES
    (@p, @v, 1);

EXEC dbo.usp_PlaceOrder
    @CustomerId = @customer,
    @Rows = @lines,
    @OrderId = @order OUTPUT;

EXEC dbo.usp_ConfirmOrder
    @ActorId = @admin,
    @OrderId = @order;

EXEC dbo.usp_ShipOrder
    @ActorId = @admin,
    @OrderId = @order;

EXEC dbo.usp_DeliverOrder
    @ActorId = @admin,
    @OrderId = @order;

EXEC dbo.usp_CompleteOrder
    @CustomerId = @customer,
    @OrderId = @order;

IF NOT EXISTS(
    SELECT 1
    FROM dbo.SalesOrder
    WHERE OrderId = @order
        AND PaymentMethod = 'COD'
        AND PaymentStatus = 'paid'
)
    THROW 51525, N'COD khong ghi nhan thanh toan.', 1;

SELECT 'PASS 12: COD full lifecycle' TestResult;

IF EXISTS(
    SELECT 1
    FROM sys.triggers
    WHERE is_disabled = 1
)
OR (
    SELECT COUNT(*)
    FROM sys.triggers
    WHERE is_ms_shipped = 0
) <> 3
    THROW 51526, N'Khong giu dung 3 trigger.', 1;

IF EXISTS(
    SELECT 1
    FROM dbo.Variant
    WHERE dbo.fn_AvailableStock(ProductId, VariantId) < 0
)
    THROW 51527, N'Am ton sau kiem thu.', 1;

IF @@TRANCOUNT <> 0
    THROW 51528, N'Ro transaction.', 1;

SELECT 'PASS 13: enabled triggers, nonnegative stock and no transaction leak' TestResult;
GO
