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
