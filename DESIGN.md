# Thiết kế CSDL bài SQL Server — 4 luồng

Phạm vi: nhập kho, đặt hàng, giao hàng, bảo hành sửa chữa. Database độc lập `TechMobile_SQLStudy_v2`.
Schema là quan hệ với cột có kiểu rõ ràng, không dùng DocumentJson của database website.
DDL đầy đủ tại `01_schema.sql`; dữ liệu chỉ là tập con nguồn đã được chiếu/lược bỏ thông tin riêng tư.

## 1. ERD

Sơ đồ vector: [ERD.svg](ERD.svg). Mermaid sau thể hiện đầy đủ các FK, gồm vai trò người thao tác.
Cardinality chiều ngược do procedure bảo đảm được ghi rõ dưới sơ đồ.

```mermaid
erDiagram
 User ||--o{ SalesOrder : customer
 User ||--o{ PurchaseReceipt : receives
 User ||--o{ WarrantyClaim : accepts
 User ||--o{ WarrantyClaimHistory : handles
 Brand ||--o{ Product : manufactures
 Category ||--o{ Product : categorizes
 Product ||--o{ Variant : has
 Supplier |o--o{ PurchaseReceipt : supplies
 PurchaseReceipt ||--o{ ReceiptLine : contains
 ReceiptLine |o--o| Device : identifies
 Variant ||--o{ Device : stocks
 Variant ||--o{ OrderLine : ordered_as
 SalesOrder ||--o{ OrderLine : contains
 OrderLine ||--o{ DeviceAllocation : fulfills
 Device ||--o{ DeviceAllocation : sale_history
 DeviceAllocation ||--o| Warranty : activates
 Warranty ||--o{ WarrantyClaim : services
 WarrantyClaim ||--o{ WarrantyClaimHistory : logs
```

- Variant có khóa ghép `(ProductId,VariantId)`; mã phiên bản chỉ được giả định duy nhất trong sản phẩm.
- Một máy có thể xuất hiện ở nhiều lần bán lịch sử; filtered unique index chỉ cho một phân bổ hiện hành.
- Một dòng nhập tối đa một máy; máy nguồn cũ có thể không có phiếu/dòng nhập. Procedure nhập tạo đủ
  cả đầu phiếu, dòng và máy trước commit. FK riêng không bảo đảm tồn tại bản ghi chiều ngược.
- Một lần bán/máy tối đa một quyền bảo hành; procedure delivered tạo đủ quyền trước commit.
- Một quyền có thể có nhiều phiếu sửa chữa nối tiếp, nhưng tối đa một phiếu đang mở.

## 2. Lược đồ quan hệ

Tên thuộc tính thường rút gọn trong bảng; xem DDL để biết toàn bộ kiểu, NULL, CHECK, DEFAULT.
`PK`: khóa chính; `FK`: khóa ngoại; `AK`: khóa ứng viên/UNIQUE.

| Quan hệ | PK | FK / AK |
|---|---|---|
| User(UserId, FullName, Role, IsActive) | UserId | Vai trò admin/staff/customer; không lưu password |
| Brand(BrandName) | BrandName | Dùng tên hãng gốc |
| Category(CategoryId, Name) | CategoryId | Giữ mã gốc |
| Product(ProductId, BrandName, CategoryId, Name, IsActive) | ProductId | FK Brand, Category; AK (BrandName,Name) |
| Variant(ProductId, VariantId, Color, RamGB, StorageGB, SalePrice, WarrantyMonths, IsActive) | (ProductId,VariantId) | FK Product; AK (ProductId,Color,RamGB,StorageGB) |
| Supplier(SupplierId, Name, IsActive) | SupplierId | Không tự sinh nguồn khi đang rỗng |
| PurchaseReceipt(ReceiptId, SupplierId, ReceivedAt, ReceivedBy, Note) | ReceiptId | FK Supplier (nullable), User |
| ReceiptLine(ReceiptLineId, ReceiptId, UnitCostAtReceipt) | ReceiptLineId | FK PurchaseReceipt |
| Device(DeviceId, ProductId, VariantId, ReceiptLineId, IMEI, Status, ReceivedAt, PurchaseCost, CostSource, Origin, HistoricalOnly) | DeviceId | FK Variant, ReceiptLine; AK IMEI; ReceiptLineId unique khi có |
| SalesOrder(OrderId, CustomerId, Status, PaymentMethod, PaymentStatus, DiscountAmount, các mốc ngày, IsImported) | OrderId | FK User |
| OrderLine(OrderLineId, OrderId, ProductId, VariantId, Quantity, UnitPriceAtOrder, WarrantyMonthsAtOrder) | OrderLineId | FK SalesOrder, Variant; AK (OrderId,ProductId,VariantId) |
| DeviceAllocation(AllocationId, OrderLineId, DeviceId, IsCurrent, Evidence, AllocatedAt, CostSnapshot, CostSnapshotSource) | AllocationId | FK OrderLine, Device; AK (OrderLineId,DeviceId) |
| Warranty(WarrantyId, AllocationId, StartedAt, ExpiresAt, Status, DateEstimated) | WarrantyId | FK DeviceAllocation; AK AllocationId |
| WarrantyClaim(ClaimId, WarrantyId, Status, ReportedIssue, ReceivedAt, ReceivedBy) | ClaimId | FK Warranty, User |
| WarrantyClaimHistory(HistoryId, ClaimId, StepNumber, Status, OccurredAt, ActorId, Note) | HistoryId | FK WarrantyClaim, User; AK (ClaimId,StepNumber) |

Mã quản lý là chuỗi 13 chữ số; UUID kỹ thuật giữ kiểu uniqueidentifier; IMEI varchar(15), không
chuyển sang số có thể mất số 0 đầu. Sequence cấp mã quản lý mới trong transaction, kiểm trùng bảng đích;
sequence không rollback và không hứa mã liên tục. Không đếm bản ghi bằng hiệu hai ID.

## 3. Chuẩn hóa tối thiểu 3NF

Quan hệ chưa chuẩn hóa minh họa:
`BanHang(OrderId, CustomerName, ProductName, BrandName, Color, RAM, Storage, Quantity,
Price, IMEI_List, SupplierName, ReceiptDate, ClaimStatusHistory, ...)`.
Một đơn nhiều dòng/máy sẽ lặp khách, hãng, tên sản phẩm và lịch sử; dễ thêm/sửa/xóa sai.

**1NF:** mỗi ô một giá trị. Tách danh sách phiên bản, IMEI, dòng đơn, dòng nhập và lịch sử bảo hành
thành từng bản ghi. RAM/dung lượng là GB dạng số, không ghép `8GB/256GB` vào một thuộc tính cấu hình.

**2NF:** với khóa tự nhiên `(OrderId,ProductId,VariantId)`, khách và thời điểm đơn chỉ phụ thuộc
OrderId nên thuộc SalesOrder; số lượng và giá thỏa thuận thuộc cả dòng. Đặc tính sản phẩm tách khỏi
khóa phiên bản `(ProductId,VariantId)`. Đầu phiếu nhập tách khỏi dòng nhập.

**3NF:** loại thông tin mô tả phụ thuộc bắc cầu khỏi các bảng giao dịch.

| Phụ thuộc hàm | Phân rã / cách giữ |
|---|---|
| ProductId → BrandName; BrandName là khóa Brand | Thông tin hãng ở Brand, không chép vào Variant/OrderLine |
| ProductId → CategoryId → Category.Name | Category riêng, Product chỉ giữ FK |
| (ProductId,VariantId) → cấu hình, giá catalog | Variant riêng; không chép cấu hình vào Device/OrderLine |
| OrderId → CustomerId → thông tin người dùng | User riêng, SalesOrder chỉ giữ FK |
| ReceiptId → SupplierId → Supplier.Name | Supplier và PurchaseReceipt riêng |
| OrderLineId → OrderId, SKU, Quantity, giá thỏa thuận | OrderLine riêng, DeviceAllocation không lặp OrderId/CustomerId |
| AllocationId → OrderLineId → OrderId → CustomerId | Warranty chỉ giữ AllocationId, không lặp khách/đơn/IMEI |
| ClaimId → WarrantyId → AllocationId | WarrantyClaimHistory chỉ giữ ClaimId và dữ kiện sự kiện |

Trong mỗi quan hệ, với các phụ thuộc đã nêu, mọi phụ thuộc không tầm thường có vế trái là siêu khóa
hoặc vế phải là thuộc tính khóa. Các khóa tự nhiên cần thiết đều có UNIQUE. Filtered unique index
là ràng buộc có điều kiện, không được diễn giải thành FD DeviceId → mọi phân bổ xuyên lịch sử.

Các dữ kiện có vẻ giống nhưng **khác ý nghĩa thời gian**:

- Variant.SalePrice là giá hiện tại; OrderLine.UnitPriceAtOrder là giá thỏa thuận của lần mua.
  Không có FD `VariantId → UnitPriceAtOrder` xuyên mọi đơn.
- ReceiptLine.UnitCostAtReceipt là giá nhập gốc; Device.PurchaseCost là giá vốn hiện hành;
  DeviceAllocation.CostSnapshot là giá vốn của lần xuất giao. Điều chỉnh hiện tại không đổi snapshot.
- Warranty.StartedAt/ExpiresAt là mốc hợp đồng của quyền đó; giữ DateEstimated đúng nguồn,
  không suy lại từ thời gian thiếu của đơn cũ.
- Không lưu tồn tổng hay tổng tiền đơn dẫn xuất; dùng functions. DiscountAmount là dữ kiện
  giảm giá tại đơn gốc, không tự suy từ giá catalog.
- Mỗi dòng nhập chỉ nhận diện một máy, SKU đặt tại Device; không chép lại SKU lên ReceiptLine.
  ReceiptLineId là khóa duy nhất có điều kiện khi có dòng nhập, tránh phụ thuộc bắc cầu SKU lặp.

NULL được giữ cho thông tin chưa biết hoặc trường riêng tư đã lược bỏ; phân biệt rõ trong README.
Bài học đạt 3NF theo tập phụ thuộc và phạm vi giản lược này, không tuyên bố schema JSON của website là 3NF thuần.

## 4. Bốn luồng

```mermaid
flowchart LR
 A[Nhập kho: kiểm SKU / IMEI / vốn] --> B[Phiếu + dòng nhập + máy available]
 B --> C[Đặt hàng: pending, giữ số lượng]
 C --> D[Xác nhận: confirmed, gán đủ IMEI FIFO]
 D --> E[Xuất: shipping, chốt snapshot]
 E --> F[Giao thành công: delivered, cấp bảo hành]
 F --> G[Khách xác nhận: completed, COD paid]
 F --> H[Tiếp nhận bảo hành còn hạn]
 H --> I[Kiểm tra] --> J[Sửa chữa] --> K[Sẵn trả] --> L[Đã trả]
 H --> M[Từ chối]
 I --> M
```

- Nhập mới không tự sinh IMEI hoặc giá vốn; Luhn kiểm trong procedure, CHECK giữ định dạng 15 số.
- Pending giữ số lượng nhưng chưa quyết định máy. `fn_AvailableStock` lấy máy available trừ giữ chỗ
  chưa được phân bổ. Confirm dùng FIFO ReceivedAt rồi DeviceId; ngày thiếu xếp cuối.
- Confirm kiểm đủ cả đơn trong một transaction. Chuyển allocated không trừ tồn lần hai.
- Ship chỉ nhận confirmed đủ máy, lưu giá vốn có thể NULL. Deliver ghi sold và cấp một quyền/máy.
- Complete kiểm đúng khách; BANK phải có xác nhận đối chiếu do caller tin cậy cung cấp.
- Claim kiểm đúng quyền/lần bán và hạn `[StartedAt,ExpiresAt)`. Sửa chữa đã tiếp nhận hợp lệ có thể
  tiếp tục sau ngày hết hạn; không kiểm lại hạn theo ngày hiện tại ở mỗi bước.

## 5. Procedures, triggers, functions và transaction

| Loại | Đối tượng |
|---|---|
| P1 | usp_ReceiveStock: PurchaseReceipt → ReceiptLine → Device |
| P2 | usp_PlaceOrder: SalesOrder → OrderLine |
| P3 | usp_ConfirmOrder: DeviceAllocation + Device + SalesOrder |
| P4 | usp_ShipOrder: DeviceAllocation snapshot + Device + SalesOrder |
| P5 | usp_DeliverOrder: SalesOrder + Device + Warranty |
| P6 | usp_CompleteOrder: xác nhận khách, ghi completed/paid |
| P7 | usp_CreateWarrantyClaim: WarrantyClaim + WarrantyClaimHistory |
| P8 | usp_UpdateWarrantyClaim: trạng thái claim + history |
| T1 | tr_OrderRules: khách hợp lệ, bước đơn đúng, đủ IMEI, không xóa lịch sử |
| T2 | tr_AllocationRules: đúng SKU, máy sẵn bán, không vượt quantity, snapshot không đổi sau xuất |
| T3 | tr_WarrantyClaimRules: quyền còn hạn lúc tiếp nhận, bước xử lý đúng, không xóa phiếu |
| F1 | fn_AvailableStock(ProductId,VariantId) |
| F2 | fn_OrderTotal(OrderId) |
| F3 | fn_IsWarrantyValid(WarrantyId,At) |

Mẫu dùng cho cả 8 procedures:

```sql
SET XACT_ABORT ON;
BEGIN TRY
 BEGIN TRAN;
 -- sp_getapplock: khóa ghi chung, owner Transaction; kiểm tra + ghi nhiều bảng.
 COMMIT;
END TRY
BEGIN CATCH
 IF XACT_STATE() <> 0 ROLLBACK;
 THROW;
END CATCH;
```

Đây là TRY/CATCH bao quanh transaction, không phải transaction lồng nhau. Procedure từ chối caller
đã có transaction. Trigger xét toàn tập inserted/deleted và tham gia transaction câu lệnh gọi;
không tự COMMIT transaction ngoài. Mã output được đặt NULL khi thất bại.

Giới hạn: caller SQL tin cậy, chưa có login/GRANT/DENY, chưa có idempotency operation log;
khóa ghi toàn bài giúp dễ chứng minh nhưng chưa tối ưu tải lớn. Mọi thao tác tùy ý của owner
không được 3 triggers bảo vệ đầy đủ. Chỉ khẳng định luồng ghi hỗ trợ qua procedures.

Seed lịch sử yêu cầu cả 15 bảng rỗng và chỉ tạm disable 3 trigger trong một transaction;
CHECK/FK/UNIQUE vẫn hoạt động. Sau insert bật lại trước commit. Lỗi rollback cả seed lẫn trạng thái
trigger. Không mở cơ chế bỏ qua trigger bằng session flag cho nghiệp vụ thường.

## 6. Phạm vi dữ liệu và điều không triển khai

Giữ nguyên 22 đơn thuần iPhone, kể cả cancelled để tra cứu. Không có procedure hủy/nhận trả/bán lại,
nhưng không xóa bằng chứng nguồn cũ. Historical backfill có Evidence='historical_backfill', không
được hiểu là đã xuất giao; máy vẫn retired và không thể được phân bổ mới. Một máy có thể tồn tại
trong các snapshot lịch sử khác nhau mà không vi phạm unique phân bổ hiện hành.

Không có giỏ hàng, review, coupon catalog, giao nhiều đợt, hoàn tiền, thanh toán nhà cung cấp hay
cổng ngân hàng. Giảm giá gốc chỉ giữ ở đơn để không thay tổng tiền khi trích. Không tự giả mốc thiếu.

Tham khảo cú pháp: [Microsoft TRY/CATCH](https://learn.microsoft.com/en-us/sql/t-sql/language-elements/try-catch-transact-sql),
[trigger nhiều dòng](https://learn.microsoft.com/en-us/sql/relational-databases/triggers/create-dml-triggers-to-handle-multiple-rows-of-data),
[filtered indexes](https://learn.microsoft.com/en-us/sql/relational-databases/indexes/create-filtered-indexes),
[transaction applock](https://learn.microsoft.com/en-us/sql/relational-databases/system-stored-procedures/sp-getapplock-transact-sql).
