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
