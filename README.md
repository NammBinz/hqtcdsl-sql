# hqtcdsl-sql — bài báo cáo SQL Server độc lập

Bốn luồng: **nhập kho → đặt hàng → giao hàng → bảo hành sửa chữa**.
Bộ mới có **15 bảng, 8 stored procedures, 3 functions, 3 DML triggers**, 7 index truy vấn
và 3 unique filtered indexes bổ sung (ngoài index của PK/UNIQUE).
Database: **`TechMobile_SQLStudy_v2`**. Không thay website, database `TechMobile`,
database bài học cũ `TechMobile_SQLStudy`, `db.json` hay file `.rar`.

## Chạy trên SSMS

1. Cần SQL Server (đã kiểm trên 2022) và SSMS. Kết nối đúng instance.
2. Mở **`00_all.sql`**, không bôi đen riêng một đoạn, bấm **Execute/F5**.
   File này đã chứa toàn bộ code và dữ liệu mẫu; không cần kết nối database project,
   Node.js, PowerShell hay bật SQLCMD Mode khi chạy bài đã đóng gói.
3. Kiểm tra Messages không có lỗi. Refresh Databases, mở `TechMobile_SQLStudy_v2`.
4. Mở `07_queries.sql` để tra catalog/tồn/đơn/IMEI/bảo hành, doanh thu và đối tượng SQL.

Chọn chạy **00_all.sql hoặc lần lượt 01 → 05**, không chạy cả hai cách.
Không cần tự tạo database trước. Mỗi lần học tiếp chỉ mở database và query, không chạy lại bộ tạo.
Nếu tên database đã có, file 01/00 báo lỗi và đặt `NOEXEC ON` để SSMS không gửi tiếp thao tác ghi.
Đóng tab/mở kết nối query mới. Không tự xóa database cũ để tránh lỗi này.
Nếu từng chạy bản trước, database cũ vẫn được giữ nguyên; bản mới nằm ở tên có `_v2`.

```sql
USE TechMobile_SQLStudy_v2;
SELECT ProductId, Name FROM dbo.Product;
SELECT IMEI, Status, Origin, HistoricalOnly FROM dbo.Device;
SELECT OrderId, Status, dbo.fn_OrderTotal(OrderId) AS Total FROM dbo.SalesOrder;
```

## File bàn giao

| File | Nội dung |
|---|---|
| `00_all.sql` | File tổng hợp DDL + DML dữ liệu nguồn + functions + procedures + triggers + indexes + truy vấn. Chạy trực tiếp trên SSMS; đủ lựa chọn nộp script thay `.bak` |
| `01_schema.sql` | Database, 15 bảng, PK/FK/CHECK/DEFAULT/UNIQUE, index, sequence và 2 table types |
| `02_functions.sql` | Tồn sẵn bán, tổng tiền đơn, kiểm tra quyền bảo hành |
| `03_triggers.sql` | Quy tắc đơn, phân bổ IMEI, tiếp nhận/chuyển bước bảo hành |
| `04_procedures.sql` | 8 nghiệp vụ, tất cả có TRY/CATCH và transaction |
| `05_sample_data.sql` | INSERT dữ liệu trích sẵn từ project; không gọi project lúc chạy |
| `06_tests.sql` | 13 nhóm kiểm thử nghiệp vụ. Chỉ chạy bằng công cụ test trên database fixture riêng |
| `07_queries.sql` | SELECT minh họa và kiểm kê đối tượng/index |
| `08_demo.sql` | Kịch bản thực hành theo 4 luồng; mặc định `@Run=0`, không ghi. Đổi thành 1 để tạo giao dịch thực hành mới trong bài học |
| `DESIGN.md` | ERD Mermaid, lược đồ quan hệ, phụ thuộc hàm và chuẩn hóa 3NF |
| `ERD.svg` | Sơ đồ vector các bảng và quan hệ để chèn vào báo cáo |
| `SOURCE_MANIFEST.json` | Số lượng, nguồn, revision, hash đối chiếu từng bảng; không chứa thông tin tài khoản |
| `TEST_REPORT.md` | Kết quả và giới hạn kiểm chứng thực tế |
| `run-study.ps1` | Cách chạy tự động thay SSMS, cần `sqlcmd` |
| `tools/` | Công cụ đóng gói, trích nguồn chỉ đọc và kiểm thử; không cần cho việc chạy SQL trên SSMS |

## Dữ liệu nguồn ngày 02/12/2026

Trích từ SQL Server **`TechMobile`**, revision **7**; không dùng JSON backup cũ.

| Dữ liệu | Số lượng |
|---|---:|
| User (chỉ mã/vai trò/trạng thái, tên đã lược bỏ) | 4 |
| Brand / Category | 1 / 1 |
| Product / Variant | 10 / 103 |
| Device | 222 |
| SalesOrder / OrderLine | 22 / 27 |
| DeviceAllocation (hiện hành và bằng chứng lịch sử) | 27 |
| Warranty / WarrantyClaim / WarrantyClaimHistory | 19 / 1 / 5 |
| Supplier / PurchaseReceipt / ReceiptLine | 0 / 0 / 0 |

- Lấy toàn bộ catalog có tên iPhone; giữ nguyên tên/giá/phiên bản đang có trong project,
  không thêm model mới. Đây vẫn là dữ liệu demo của project, không phải bằng chứng hàng hóa thật.
- Chọn nguyên 22 đơn chỉ chứa iPhone. Loại 4 đơn hỗn hợp hãng để không cắt dòng làm sai tổng tiền.
- Nguồn có 223 máy iPhone: loại 1 máy đang gắn với đơn hỗn hợp đã loại, còn 222 máy.
  13 máy `historicalOnly` vẫn `retired`; nguồn gốc mô phỏng được giữ, không đưa vào sẵn bán.
- Giữ ID quản lý 13 chữ số, UUID thiết bị/dòng đơn, IMEI và FK tương ứng.
  Liên kết phân bổ hoặc sự kiện history vốn chưa có ID riêng được cấp UUID kỹ thuật xác định
  từ khóa nguồn; không đổi ID thực thể gốc. Hãng dùng chính tên gốc làm khóa, không bịa mã hãng.
- Giữ giá bán đã chốt, giảm giá của đơn, giá vốn/snapshot và dấu nguồn vốn demo.
  Không lấy giá hiện tại ghi đè giá cũ. Không suy vốn thiếu bằng 0.
- Có 6 đơn hoàn thành thiếu CompletedAt: giữ NULL và loại khỏi doanh thu theo ngày.
- Lược bỏ tên, password, username, email, điện thoại, địa chỉ và nội dung tự do của phiếu/history
  nguồn. NULL ở các trường được nêu là **đã lược bỏ vì riêng tư**, không phải dữ liệu tự bịa.
  Các ghi chú thực hành mới do người học tạo vẫn được lưu đầy đủ.
- Nguồn chưa có nhà cung cấp/phiếu nhập: ba bảng này để rỗng; máy cũ có ReceiptLineId=NULL.
  Không tự dựng phiếu nhập cho máy cũ. Nhập mới cho phép SupplierId=NULL (chưa xác định),
  giá vốn NULL (chưa biết); không sinh tự động nhà cung cấp, vốn hay IMEI.
- Các trạng thái cancelled/return_pending/quarantine và bằng chứng bán lại cũ được giữ để đọc.
  Bốn luồng mới không triển khai hủy, nhận trả hay bán lại.

## Luồng và ranh giới

Đơn mới: `pending → confirmed → shipping → delivered → completed`.
Đặt hàng giữ số lượng; xác nhận mới chọn đủ IMEI FIFO. Shipping chốt snapshot; delivered cấp
bảo hành từng máy. Complete là khách xác nhận; COD ghi paid tại đó. BANK phải có xác nhận đối chiếu.
Bài học dùng `@ActorId/@CustomerId` từ caller tin cậy; chúng không thay thế đăng nhập hay xác thực ngân hàng.

Bảo hành: `received → inspecting → repairing → ready → returned`, có nhánh rejected từ hai bước đầu.
Tiếp nhận cần quyền còn hạn và không có phiếu đang mở; đã tiếp nhận trong hạn thì có thể tiếp tục
sửa chữa dù sau đó hết hạn. Mỗi lần cập nhật phải có ghi chú, đồng thời lưu history trong transaction.

`08_demo.sql` mặc định không thực thi giao dịch. Khi đổi `@Run=1`, nó dùng SKU và người dùng có
sẵn để tạo một đơn/bảo hành **thực hành mới**, không gắn nhãn lịch sử gốc. Phần nhập kho cần
điền `@NewIMEI` hợp lệ chưa tồn tại; không có mã giả điền sẵn. Test nhập kho dương sử dụng lại
IMEI nguồn bằng cách di chuyển một máy chưa bán **chỉ trong fixture sẽ xóa**, không sửa seed.

Mỗi procedure sở hữu transaction, từ chối transaction ngoài; SQL applock tuần tự hóa ghi giữa
các connection. Retry bước đã chạy bị từ chối, không nhân đôi máy/bảo hành. Không có operation log
idempotency như website. Tất cả caller có quyền owner vẫn có thể ALTER/DISABLE trigger hoặc
sửa bảng trực tiếp; luồng ghi được hỗ trợ là qua 8 procedures. Bài học không triển khai GRANT/DENY.

## PowerShell và kiểm thử (tùy chọn, tại thư mục gốc repo)

```powershell
# Khởi tạo V2 một lần; cần sqlcmd, Windows authentication và quyền tạo database.
powershell -NoProfile -ExecutionPolicy Bypass -File .\run-study.ps1
# Instance SQL Express: thêm -Server '.\SQLEXPRESS'

# Test không sửa database bài học đã dùng; chỉ tạo/xóa fixture mới có marker.
node .\tools\test-study.cjs
# Kiểm tra thêm bản SQL tổng hợp:
node .\tools\test-study.cjs --bundle --sqlcmd
```

`-WithTests` của runner khởi tạo rồi gọi test fixture riêng, không chạy 06 vào V2.
Test dùng dữ liệu SQL mẫu đã đóng gói, không bắt buộc có database website TechMobile. Nếu database
nguồn có trên máy, test chỉ đọc revision để kiểm tra không thay đổi; không có thì ghi rõ bỏ qua đối chiếu nguồn.
Không chạy lại runner chỉ để test một database đã có; gọi lệnh Node phía trên.
Các file SQL chạy độc lập trên SSMS, không cần Node hay source website. Nếu muốn dùng các công cụ Node,
chạy `npm install` một lần trong repo này để cài các driver được khai báo trong package.json.
Cần Node.js 20 trở lên và ODBC Driver 17 cho các công cụ SQL.
Không chạy test React/build vì bài này không thay ứng dụng.

Công cụ tái trích nguồn `tools/export-project.cjs` là tùy chọn cho người đang có database nguồn TechMobile, có đọc
SQL project trong shared-lock transaction; kết quả ghi đúng thư mục bài học. Không cần chạy nó
khi nộp/chạy bài. Nếu nguồn có phiếu nhập mới hoặc đơn hỗn hợp giữ tồn, công cụ dừng để yêu cầu
rà soát ánh xạ; không tự đoán dữ liệu còn thiếu. Sau thay đổi SQL, chạy `tools/package.cjs`
để cập nhật `00_all.sql` rồi kiểm thử lại. Các bản cũ được giữ ở `artifacts/previous-version/`;
artifacts không thuộc bộ nộp. Chưa tạo file `.bak`; bộ `.sql` là bản bàn giao chính.

## Quy ước trình bày SQL đã duyệt

Toàn bộ 9 file SQL bàn giao (00 đến 08) dùng thụt 4 dấu cách, tham số và danh sách cột
được tách dòng, có dòng trống giữa các phần. Dấu mở ngoặc đi liền tên hàm; các biểu thức
ngắn như SUM/CONVERT có thể nằm cùng dòng. Các khối TRY/CATCH, BEGIN/END và CASE phức tạp
được xuống dòng rõ ràng. Comment `--` viết tiếng Việt có dấu, có tiêu đề phân cách từng phần.
Giá trị dữ liệu, chuỗi thông báo đang có, tên bảng/cột và điều kiện nghiệp vụ được giữ nguyên.

Công cụ bảo trì bố cục (không kết nối hay ghi database):

```powershell
node .\tools\format-sql.cjs
node .\tools\package.cjs
```

Formatter tận dụng ScriptDom đi kèm SSMS 21/20 đã cài, không tải thêm dependency. Đây chỉ là
công cụ phát triển; người nhận bộ SQL không cần chạy formatter để mở/chạy trên SSMS.
Công cụ chỉ dùng bố cục tham chiếu của ScriptDom; mọi token câu lệnh và literal đầu ra vẫn lấy
từ SQL gốc, sau đó được phân tích/đối chiếu lại. Không lấy bản SQL do ScriptDom sinh làm mã nghiệp vụ.
Generator procedures và seed cũng áp dụng cùng bố cục, tránh sinh lại code dồn một dòng.
File 00 được gộp lại từ các file đã định dạng; file 06/08 vẫn là kiểm thử/thực hành riêng.

Bản trước định dạng được giữ trong `artifacts/before-format/`, không thuộc bộ nộp.
Việc định dạng chỉ sửa file; không ALTER procedures/triggers trong database đang dùng và không
nạp lại dữ liệu. Khi học tiếp vẫn mở database hiện tại và query bình thường.
