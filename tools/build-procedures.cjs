// Regenerate only the independent study procedures; no SQL connection.
const {formatSql}=require('./format-sql.cjs');
const fs=require('node:fs');const path=require('node:path');
const staff="IF NOT EXISTS(SELECT 1 FROM dbo.[User] WHERE UserId=@ActorId AND IsActive=1 AND Role IN('admin','staff')) THROW 51202,N'Can nhan vien dang hoat dong.',1;";
const orderState=status=>`${staff}\n IF NOT EXISTS(SELECT 1 FROM dbo.SalesOrder WITH(UPDLOCK,HOLDLOCK) WHERE OrderId=@OrderId AND Status='${status}') THROW 51220,N'Don khong o trang thai ${status}.',1;`;
const definitions=[
['usp_ReceiveStock',`@ActorId char(13),@Rows dbo.StockInput READONLY,@ReceiptId char(13) OUTPUT,@SupplierId char(13)=NULL,@Note nvarchar(500)=NULL`,`
 IF NOT EXISTS(SELECT 1 FROM dbo.[User] WHERE UserId=@ActorId AND IsActive=1 AND Role='admin') THROW 51202,N'Chi admin duoc nhap kho.',1;
 IF @SupplierId IS NOT NULL AND NOT EXISTS(SELECT 1 FROM dbo.Supplier WHERE SupplierId=@SupplierId AND IsActive=1) THROW 51203,N'Nha cung cap khong hop le.',1;
 IF NOT EXISTS(SELECT 1 FROM @Rows) OR (SELECT COUNT(*) FROM @Rows)>500 THROW 51204,N'Phieu can 1-500 may.',1;
 IF EXISTS(SELECT 1 FROM @Rows r JOIN dbo.Device d ON d.IMEI=r.IMEI) THROW 51205,N'IMEI da ton tai.',1;
 IF EXISTS(SELECT 1 FROM @Rows WHERE DATALENGTH(IMEI)<>15 OR IMEI LIKE '%[^0-9]%' OR Origin NOT IN('manual','demo_generated')) THROW 51206,N'IMEI/nguon nhap khong hop le.',1;
 IF EXISTS(SELECT r.IMEI FROM @Rows r CROSS JOIN(VALUES(1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12),(13),(14),(15))p(n)
 GROUP BY r.IMEI HAVING SUM(CASE WHEN n%2=0 THEN
 CASE WHEN (ASCII(SUBSTRING(r.IMEI,n,1))-48)*2>9 THEN (ASCII(SUBSTRING(r.IMEI,n,1))-48)*2-9 ELSE (ASCII(SUBSTRING(r.IMEI,n,1))-48)*2 END
 ELSE ASCII(SUBSTRING(r.IMEI,n,1))-48 END)%10<>0) THROW 51207,N'IMEI sai checksum Luhn.',1;
 IF EXISTS(SELECT 1 FROM @Rows r LEFT JOIN dbo.Variant v ON v.ProductId=r.ProductId AND v.VariantId=r.VariantId LEFT JOIN dbo.Product p ON p.ProductId=v.ProductId
 WHERE v.VariantId IS NULL OR v.IsActive=0 OR p.IsActive=0) THROW 51208,N'SKU khong ton tai/ngung ban.',1;
 SET @ReceiptId=CONVERT(char(13),NEXT VALUE FOR dbo.ManagementId);
 WHILE EXISTS(SELECT 1 FROM dbo.PurchaseReceipt WHERE ReceiptId=@ReceiptId) SET @ReceiptId=CONVERT(char(13),NEXT VALUE FOR dbo.ManagementId);
 INSERT dbo.PurchaseReceipt(ReceiptId,SupplierId,ReceivedAt,ReceivedBy,Note) VALUES(@ReceiptId,@SupplierId,@now,@ActorId,@Note);
 DECLARE @imei varchar(15),@p char(13),@v char(13),@cost decimal(18,0),@origin varchar(50),@line uniqueidentifier;
 DECLARE stock_cursor CURSOR LOCAL FAST_FORWARD FOR SELECT IMEI,ProductId,VariantId,UnitCost,Origin FROM @Rows;
 OPEN stock_cursor; FETCH NEXT FROM stock_cursor INTO @imei,@p,@v,@cost,@origin;
 WHILE @@FETCH_STATUS=0
 BEGIN
  SET @line=NEWID();
  INSERT dbo.ReceiptLine(ReceiptLineId,ReceiptId,UnitCostAtReceipt) VALUES(@line,@ReceiptId,@cost);
  INSERT dbo.Device(ProductId,VariantId,ReceiptLineId,IMEI,ReceivedAt,PurchaseCost,CostSource,Origin)
  VALUES(@p,@v,@line,@imei,@now,@cost,CASE WHEN @cost IS NULL THEN NULL ELSE N'receipt' END,@origin);
  FETCH NEXT FROM stock_cursor INTO @imei,@p,@v,@cost,@origin;
 END;
 CLOSE stock_cursor; DEALLOCATE stock_cursor;
`,'@ReceiptId'],
['usp_PlaceOrder',`@CustomerId char(13),@Rows dbo.OrderInput READONLY,@OrderId char(13) OUTPUT,@PaymentMethod varchar(4)='COD'`,`
 IF NOT EXISTS(SELECT 1 FROM dbo.[User] WHERE UserId=@CustomerId AND IsActive=1 AND Role='customer') THROW 51210,N'Khach hang khong hop le.',1;
 IF @PaymentMethod IS NULL OR @PaymentMethod NOT IN('COD','BANK') THROW 51211,N'Phuong thuc thanh toan khong hop le.',1;
 IF NOT EXISTS(SELECT 1 FROM @Rows) OR (SELECT SUM(CONVERT(bigint,Quantity)) FROM @Rows)>500 THROW 51212,N'Don can 1-500 may.',1;
 IF EXISTS(SELECT 1 FROM @Rows r LEFT JOIN dbo.Variant v ON v.ProductId=r.ProductId AND v.VariantId=r.VariantId LEFT JOIN dbo.Product p ON p.ProductId=v.ProductId
 WHERE v.VariantId IS NULL OR v.IsActive=0 OR p.IsActive=0 OR dbo.fn_AvailableStock(r.ProductId,r.VariantId)<r.Quantity) THROW 51213,N'SKU ngung ban hoac khong du ton.',1;
 SET @OrderId=CONVERT(char(13),NEXT VALUE FOR dbo.ManagementId);
 WHILE EXISTS(SELECT 1 FROM dbo.SalesOrder WHERE OrderId=@OrderId) SET @OrderId=CONVERT(char(13),NEXT VALUE FOR dbo.ManagementId);
 INSERT dbo.SalesOrder(OrderId,CustomerId,PaymentMethod,DiscountAmount,CreatedAt) VALUES(@OrderId,@CustomerId,@PaymentMethod,0,@now);
 INSERT dbo.OrderLine(OrderId,ProductId,VariantId,Quantity,UnitPriceAtOrder,WarrantyMonthsAtOrder)
 SELECT @OrderId,v.ProductId,v.VariantId,r.Quantity,v.SalePrice,v.WarrantyMonths FROM @Rows r JOIN dbo.Variant v ON v.ProductId=r.ProductId AND v.VariantId=r.VariantId;
`,'@OrderId'],
['usp_ConfirmOrder',`@ActorId char(13),@OrderId char(13)`,`
 ${orderState('pending')}
 IF NOT EXISTS(SELECT 1 FROM dbo.OrderLine WHERE OrderId=@OrderId) THROW 51221,N'Don rong.',1;
 IF EXISTS(SELECT 1 FROM dbo.OrderLine l JOIN dbo.Variant v ON v.ProductId=l.ProductId AND v.VariantId=l.VariantId JOIN dbo.Product p ON p.ProductId=v.ProductId
 WHERE l.OrderId=@OrderId AND(v.IsActive=0 OR p.IsActive=0 OR (SELECT COUNT_BIG(*) FROM dbo.Device d WHERE d.ProductId=l.ProductId AND d.VariantId=l.VariantId AND d.Status='available' AND d.HistoricalOnly=0
 AND NOT EXISTS(SELECT 1 FROM dbo.DeviceAllocation a WHERE a.DeviceId=d.DeviceId AND a.IsCurrent=1))<l.Quantity)) THROW 51222,N'Khong du may de xac nhan toan don.',1;
 INSERT dbo.DeviceAllocation(OrderLineId,DeviceId,AllocatedAt)
 SELECT l.OrderLineId,pick.DeviceId,@now FROM dbo.OrderLine l CROSS APPLY(
 SELECT TOP(l.Quantity) d.DeviceId FROM dbo.Device d WITH(UPDLOCK,HOLDLOCK)
 WHERE d.ProductId=l.ProductId AND d.VariantId=l.VariantId AND d.Status='available' AND d.HistoricalOnly=0
 AND NOT EXISTS(SELECT 1 FROM dbo.DeviceAllocation a WHERE a.DeviceId=d.DeviceId AND a.IsCurrent=1)
 ORDER BY CASE WHEN d.ReceivedAt IS NULL THEN 1 ELSE 0 END,d.ReceivedAt,d.DeviceId)pick WHERE l.OrderId=@OrderId;
 UPDATE d SET Status='allocated' FROM dbo.Device d JOIN dbo.DeviceAllocation a ON a.DeviceId=d.DeviceId JOIN dbo.OrderLine l ON l.OrderLineId=a.OrderLineId WHERE l.OrderId=@OrderId AND a.IsCurrent=1;
 UPDATE dbo.SalesOrder SET Status='confirmed',ConfirmedAt=@now WHERE OrderId=@OrderId;
`],
['usp_ShipOrder',`@ActorId char(13),@OrderId char(13)`,`
 ${orderState('confirmed')}
 IF EXISTS(SELECT 1 FROM dbo.DeviceAllocation a JOIN dbo.OrderLine l ON l.OrderLineId=a.OrderLineId JOIN dbo.Device d ON d.DeviceId=a.DeviceId WHERE l.OrderId=@OrderId AND a.IsCurrent=1 AND(d.Status<>'allocated' OR d.HistoricalOnly=1)) THROW 51223,N'May chua o trang thai da phan bo.',1;
 UPDATE a SET Evidence='shipped_snapshot',CostSnapshot=d.PurchaseCost,CostSnapshotSource=d.CostSource
 FROM dbo.DeviceAllocation a JOIN dbo.Device d ON d.DeviceId=a.DeviceId JOIN dbo.OrderLine l ON l.OrderLineId=a.OrderLineId WHERE l.OrderId=@OrderId AND a.IsCurrent=1;
 UPDATE d SET Status='shipping' FROM dbo.Device d JOIN dbo.DeviceAllocation a ON a.DeviceId=d.DeviceId JOIN dbo.OrderLine l ON l.OrderLineId=a.OrderLineId WHERE l.OrderId=@OrderId AND a.IsCurrent=1;
 UPDATE dbo.SalesOrder SET Status='shipping',ShippedAt=@now WHERE OrderId=@OrderId;
`],
['usp_DeliverOrder',`@ActorId char(13),@OrderId char(13)`,`
 ${orderState('shipping')}
 IF EXISTS(SELECT 1 FROM dbo.DeviceAllocation a JOIN dbo.OrderLine l ON l.OrderLineId=a.OrderLineId JOIN dbo.Device d ON d.DeviceId=a.DeviceId WHERE l.OrderId=@OrderId AND a.IsCurrent=1 AND(d.Status<>'shipping' OR a.Evidence<>'shipped_snapshot')) THROW 51224,N'May chua duoc xuat giao.',1;
 IF EXISTS(SELECT 1 FROM dbo.OrderLine WHERE OrderId=@OrderId AND WarrantyMonthsAtOrder IS NULL) THROW 51225,N'Thieu thoi han bao hanh da thoa thuan.',1;
 UPDATE dbo.SalesOrder SET Status='delivered',DeliveredAt=@now WHERE OrderId=@OrderId;
 UPDATE d SET Status='sold' FROM dbo.Device d JOIN dbo.DeviceAllocation a ON a.DeviceId=d.DeviceId JOIN dbo.OrderLine l ON l.OrderLineId=a.OrderLineId WHERE l.OrderId=@OrderId AND a.IsCurrent=1;
 DECLARE @a uniqueidentifier,@months smallint,@w char(13);
 DECLARE warranty_cursor CURSOR LOCAL FAST_FORWARD FOR SELECT a.AllocationId,l.WarrantyMonthsAtOrder FROM dbo.DeviceAllocation a JOIN dbo.OrderLine l ON l.OrderLineId=a.OrderLineId WHERE l.OrderId=@OrderId AND a.IsCurrent=1;
 OPEN warranty_cursor;FETCH NEXT FROM warranty_cursor INTO @a,@months;
 WHILE @@FETCH_STATUS=0
 BEGIN
  SET @w=CONVERT(char(13),NEXT VALUE FOR dbo.ManagementId);
  WHILE EXISTS(SELECT 1 FROM dbo.Warranty WHERE WarrantyId=@w) SET @w=CONVERT(char(13),NEXT VALUE FOR dbo.ManagementId);
  INSERT dbo.Warranty(WarrantyId,AllocationId,StartedAt,ExpiresAt) VALUES(@w,@a,@now,DATEADD(month,@months,@now));
  FETCH NEXT FROM warranty_cursor INTO @a,@months;
 END;
 CLOSE warranty_cursor;DEALLOCATE warranty_cursor;
`],
['usp_CompleteOrder',`@CustomerId char(13),@OrderId char(13),@BankPaymentVerified bit=0`,`
 IF NOT EXISTS(SELECT 1 FROM dbo.[User] WHERE UserId=@CustomerId AND IsActive=1 AND Role='customer') THROW 51210,N'Khach hang khong hop le.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.SalesOrder WITH(UPDLOCK,HOLDLOCK) WHERE OrderId=@OrderId AND CustomerId=@CustomerId AND Status='delivered') THROW 51230,N'Sai khach hoac don chua delivered.',1;
 IF EXISTS(SELECT 1 FROM dbo.SalesOrder WHERE OrderId=@OrderId AND PaymentMethod='BANK') AND ISNULL(@BankPaymentVerified,0)=0 THROW 51231,N'Can xac minh chuyen khoan truoc khi hoan thanh.',1;
 UPDATE dbo.SalesOrder SET Status='completed',CompletedAt=@now,PaymentStatus='paid',PaidAt=COALESCE(PaidAt,@now) WHERE OrderId=@OrderId;
`],
['usp_CreateWarrantyClaim',`@ActorId char(13),@WarrantyId char(13),@Issue nvarchar(1000),@ClaimId char(13) OUTPUT`,`
 ${staff}
 IF NULLIF(LTRIM(RTRIM(@Issue)),N'') IS NULL THROW 51240,N'Can mo ta loi.',1;
 IF dbo.fn_IsWarrantyValid(@WarrantyId,@now)=0 THROW 51241,N'Bao hanh het han/khong hop le.',1;
 IF EXISTS(SELECT 1 FROM dbo.WarrantyClaim WITH(UPDLOCK,HOLDLOCK) WHERE WarrantyId=@WarrantyId AND Status NOT IN('returned','rejected')) THROW 51242,N'Da co phieu dang mo.',1;
 SET @ClaimId=CONVERT(char(13),NEXT VALUE FOR dbo.ManagementId);
 WHILE EXISTS(SELECT 1 FROM dbo.WarrantyClaim WHERE ClaimId=@ClaimId) SET @ClaimId=CONVERT(char(13),NEXT VALUE FOR dbo.ManagementId);
 INSERT dbo.WarrantyClaim(ClaimId,WarrantyId,ReportedIssue,ReceivedAt,ReceivedBy) VALUES(@ClaimId,@WarrantyId,LTRIM(RTRIM(@Issue)),@now,@ActorId);
 INSERT dbo.WarrantyClaimHistory(ClaimId,StepNumber,Status,OccurredAt,ActorId,Note) VALUES(@ClaimId,1,'received',@now,@ActorId,LTRIM(RTRIM(@Issue)));
`,'@ClaimId'],
['usp_UpdateWarrantyClaim',`@ActorId char(13),@ClaimId char(13),@Status varchar(12),@Note nvarchar(1000)`,`
 ${staff}
 IF NULLIF(LTRIM(RTRIM(@Note)),N'') IS NULL THROW 51243,N'Can ghi chu xu ly.',1;
 DECLARE @prior varchar(12);
 SELECT @prior=Status FROM dbo.WarrantyClaim WITH(UPDLOCK,HOLDLOCK) WHERE ClaimId=@ClaimId;
 IF @prior IS NULL THROW 51244,N'Khong tim thay phieu.',1;
 IF @Status IS NULL OR NOT((@prior='received' AND @Status IN('inspecting','rejected')) OR(@prior='inspecting' AND @Status IN('repairing','rejected'))
 OR(@prior='repairing' AND @Status='ready') OR(@prior='ready' AND @Status='returned')) THROW 51245,N'Buoc xu ly bao hanh khong hop le.',1;
 UPDATE dbo.WarrantyClaim SET Status=@Status WHERE ClaimId=@ClaimId;
 INSERT dbo.WarrantyClaimHistory(ClaimId,StepNumber,Status,OccurredAt,ActorId,Note)
 SELECT @ClaimId,COALESCE(MAX(StepNumber),0)+1,@Status,@now,@ActorId,LTRIM(RTRIM(@Note)) FROM dbo.WarrantyClaimHistory WHERE ClaimId=@ClaimId;
`]
];
let code=`USE TechMobile_SQLStudy_v2;\nGO\nSET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON; SET ANSI_PADDING ON;\nSET ANSI_WARNINGS ON; SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON; SET NUMERIC_ROUNDABORT OFF;\nGO\n-- 8 procedures. Caller tin cay; ActorId/CustomerId khong phai co che dang nhap.\n-- Moi procedure so huu transaction, tu choi transaction ngoai; khong COMMIT cua caller.\n`;
for(const [name,params,body,out] of definitions){code+=`CREATE PROCEDURE dbo.${name}\n ${params}\nAS\nBEGIN\n SET NOCOUNT ON; SET XACT_ABORT ON;\n SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON; SET ANSI_PADDING ON;\n SET ANSI_WARNINGS ON; SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON; SET NUMERIC_ROUNDABORT OFF;\n ${out?`SET ${out}=NULL;`:''}\n IF @@TRANCOUNT<>0 THROW 51200,N'Goi procedure ngoai transaction khac.',1;\n BEGIN TRY\n  BEGIN TRAN;\n  DECLARE @rc int,@now datetime2(3)=SYSUTCDATETIME();\n  EXEC @rc=sys.sp_getapplock @Resource=N'TechMobile.SQLStudy.v2.Write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;\n  IF @rc<0 THROW 51201,N'Khong lay duoc khoa nghiep vu.',1;\n${body}\n  COMMIT;\n END TRY\n BEGIN CATCH\n  IF XACT_STATE()<>0 ROLLBACK;\n  ${out?`SET ${out}=NULL;`:''}\n  THROW;\n END CATCH;\nEND;\nGO\n\n`;}
fs.writeFileSync(path.join(__dirname,'../04_procedures.sql'),formatSql(code,'04_procedures.sql'),'utf8');
