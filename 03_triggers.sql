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
