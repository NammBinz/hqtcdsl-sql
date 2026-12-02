-- ============================================================
-- THỰC HÀNH BỐN LUỒNG NGHIỆP VỤ
-- ============================================================

-- Thực hành tương tác trên database bài học; mặc định không ghi dữ liệu.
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

DECLARE @Run BIT = 0;

-- Đổi thành 1 khi muốn tạo đơn và bảo hành thực hành trong bài học.
IF @Run = 0
BEGIN
    SELECT N'Doi @Run=1 de thuc hanh. Khong chay lai 01/05. Moi lan chay tao don moi.' Instructions;

    RETURN;
END;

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
    @order CHAR(13),
    @claim CHAR(13),
    @warranty CHAR(13);

SELECT TOP(1) @p = v.ProductId,
            @v = v.VariantId
FROM dbo.Variant v
JOIN dbo.Product p ON p.ProductId = v.ProductId
WHERE v.IsActive = 1
    AND p.IsActive = 1
    AND dbo.fn_AvailableStock(v.ProductId, v.VariantId) > 0
ORDER BY v.ProductId, v.VariantId;

IF @p IS NULL
    THROW 51600, N'Het may san ban trong bai hoc.', 1;

-- A. Nhập kho tùy chọn: chỉ nhận IMEI hợp lệ chưa có trong bài học; không tự sinh IMEI.
DECLARE
    @NewIMEI VARCHAR(15) = NULL,
    @NewUnitCost DECIMAL(18, 0) = NULL,
    @receipt CHAR(13),
    @stock dbo.StockInput;

IF @NewIMEI IS NOT NULL
BEGIN
    INSERT @stock(
        IMEI,
        ProductId,
        VariantId,
        UnitCost
    )
    VALUES
        (@NewIMEI, @p, @v, @NewUnitCost);

    EXEC dbo.usp_ReceiveStock
        @ActorId = @admin,
        @Rows = @stock,
        @ReceiptId = @receipt OUTPUT,
        @SupplierId = NULL,
        @Note = N'Phieu thuc hanh moi';

    SELECT @receipt NewPracticeReceipt;
END;

-- B. Đặt hàng: dùng đúng SKU iPhone và mã tài khoản từ nguồn.
DECLARE @lines dbo.OrderInput;

INSERT @lines
VALUES
    (@p, @v, 1);

EXEC dbo.usp_PlaceOrder
    @CustomerId = @customer,
    @Rows = @lines,
    @OrderId = @order OUTPUT,
    @PaymentMethod = 'COD';

SELECT @order PracticeOrder,
    'pending' Status,
    dbo.fn_OrderTotal(@order) Total;

-- C. Giao hàng: chạy đúng thứ tự; khách hàng xác nhận ở bước cuối.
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

-- D. Bảo hành: tạo phiếu thực hành mới, không mở lại phiếu lịch sử đã trả của nguồn.
SELECT @warranty = w.WarrantyId
FROM dbo.Warranty w
JOIN dbo.DeviceAllocation a ON a.AllocationId = w.AllocationId
JOIN dbo.OrderLine l ON l.OrderLineId = a.OrderLineId
WHERE l.OrderId = @order;

EXEC dbo.usp_CreateWarrantyClaim
    @ActorId = @admin,
    @WarrantyId = @warranty,
    @Issue = N'Phieu thuc hanh quy trinh bao hanh',
    @ClaimId = @claim OUTPUT;

EXEC dbo.usp_UpdateWarrantyClaim
    @ActorId = @admin,
    @ClaimId = @claim,
    @Status = 'inspecting',
    @Note = N'Thuc hanh: kiem tra';

EXEC dbo.usp_UpdateWarrantyClaim
    @ActorId = @admin,
    @ClaimId = @claim,
    @Status = 'repairing',
    @Note = N'Thuc hanh: sua chua';

EXEC dbo.usp_UpdateWarrantyClaim
    @ActorId = @admin,
    @ClaimId = @claim,
    @Status = 'ready',
    @Note = N'Thuc hanh: san tra';

EXEC dbo.usp_UpdateWarrantyClaim
    @ActorId = @admin,
    @ClaimId = @claim,
    @Status = 'returned',
    @Note = N'Thuc hanh: da tra';

SELECT @order PracticeOrder,
    @warranty PracticeWarranty,
    @claim PracticeClaim;

SELECT *
FROM dbo.WarrantyClaimHistory
WHERE ClaimId = @claim
ORDER BY StepNumber;
GO
