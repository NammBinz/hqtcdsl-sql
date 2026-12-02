# Báo cáo kiểm thử — SQL Server Study V2 — 02/12/2026

## Kết quả cuối cùng

| Hạng mục | Kết quả |
|---|---|
| Schema thực tế | 15 bảng, 8 procedures, 3 scalar functions, 3 DML triggers; tất cả trigger bật |
| File rời 01 → 05 qua driver SQL | Đạt |
| File tổng hợp 00_all.sql qua driver SQL | Đạt |
| File tổng hợp 00_all.sql qua sqlcmd | Đạt trên database test mới |
| Dữ liệu nguồn → SQL bài học | Hash toàn bộ các cột của cả 15 bảng khớp bản chiếu nguồn đã lược bỏ thông tin riêng tư |
| T-SQL nghiệp vụ | **13/13 nhóm đạt** |
| Hai kết nối độc lập | **2/2 ca cạnh tranh đạt**: chiếc máy cuối và IMEI nhập trùng |
| Seed chạy lại | Từ chối với lỗi 51402, không ghi đè hoặc disable sót trigger |
| Mở lại file 00 trên database đã có | Guard chặn mọi batch ghi sau, kể cả sqlcmd không bật -b (mô phỏng SSMS tiếp tục sau lỗi) |
| File 06 mở nhầm vào database bài học | Guard chặn; dữ liệu bài học giữ nguyên |
| 07_queries.sql và 08_demo.sql mặc định | Chạy được; demo @Run=0 không ghi |
| Database bài học đã cài | TechMobile_SQLStudy_v2, toàn bộ dữ liệu vẫn khớp seed sau kiểm tra guard |
| Nguồn website | TechMobile revision **7 → 7**, chỉ SELECT/shared lock, không có lệnh ghi nguồn |

Môi trường: SQL Server 2022 **16.0.1000.6**, Windows Authentication, ODBC Driver 17;
Node với driver hiện có trong repository và sqlcmd. Đã thêm đầy đủ SET options cần thiết cho
filtered indexes vào các script và procedure, cùng -I trong runner; không dựa vào mặc định của driver.
Lần kiểm tra sqlcmd đầu đã phát hiện khác biệt QUOTED_IDENTIFIER, đã sửa và kiểm lại bản tổng hợp
trên database mới thành công. Database V2 cài dở lúc đầu được xác minh đúng 9 bảng rỗng rồi hoàn tất
phần schema còn lại; không drop/reset database và không thay dữ liệu người dùng.

## 13 nhóm T-SQL

1. Giữ provenance/historicalOnly; máy lịch sử vẫn retired; không tự điền CompletedAt thiếu.
2. IMEI đã có bị từ chối trước ghi, không tạo phiếu nhập dở.
3. Gây lỗi SQL có chủ đích lúc ghi Device sau đầu phiếu/dòng nhập: cả ba bảng rollback, output NULL.
4. Nhập thành công IMEI nguồn vào một phiếu thực hành mới trong fixture; liên kết dòng/máy đúng.
5. Khách bị khóa không tạo đơn.
6. Pending giữ số lượng; đổi giá catalog không đổi tổng tiền đơn đã chốt.
7. INSERT phân bổ nhiều dòng có một SKU sai: toàn statement rollback.
8. Kiểm role, thứ tự bước đơn, FIFO, không trừ tồn lần hai và không phân bổ lặp khi xác nhận lại.
9. Shipping chốt cost snapshot, chỉnh giá hiện tại không đổi snapshot; delivered cấp đủ hai quyền;
   BANK chưa xác minh không hoàn thành, xác minh rồi mới hoàn thành/paid.
10. Kiểm hai biên ngày bảo hành, chặn phiếu mở trùng và nhảy bước xử lý.
11. Gây lỗi SQL khi ghi history: trạng thái claim cũng rollback; sau đó chạy đủ 5 bước/lịch sử.
12. Luồng COD đầy đủ, khách xác nhận chuyển paid đúng lúc hoàn thành.
13. Không còn transaction rò, không âm tồn, đúng 3 trigger và đều enabled.

Các trigger gây lỗi thử nghiệm chỉ được tạo trong fixture rồi xóa. Không đưa chúng vào schema bàn giao.
Test nhập dương di chuyển một máy nguồn chưa bán trong fixture rồi nhận lại chính IMEI đó;
không sinh sản phẩm/IMEI mới vào dữ liệu seed và không dựng phiếu nhập giả cho nguồn.

## 2 ca hai connection

- Giữ trước phần tồn dư để chỉ còn một chiếc sẵn bán; hai pool đồng thời đặt một chiếc:
  đúng một thành công, một lỗi nghiệp vụ 51213, tồn sẵn bán về 0.
- Hai pool cùng nhập một IMEI nguồn vào fixture: đúng một thành công, một lỗi 51205;
  không tạo hai máy hay hai phiếu hợp lệ cho cùng mã.

Bắt lỗi nghiệp vụ bằng TRY/CATCH ngay trong batch test để lấy ERROR_NUMBER của SQL;
tránh trường hợp driver ODBC trả thông báo prepared-statement thay cho mã lỗi gốc khi transaction abort.
Không chấp nhận lỗi driver bất kỳ làm bằng chứng kiểm tra nghiệp vụ thành công.

## Dữ liệu seed đã kiểm

4 User (chỉ mã/vai trò/trạng thái), 1 Brand, 1 Category, **10 Product, 103 Variant, 222 Device,
22 SalesOrder, 27 OrderLine, 27 DeviceAllocation, 19 Warranty, 1 WarrantyClaim, 5 history**.
Supplier, PurchaseReceipt, ReceiptLine đều rỗng theo nguồn. 13 máy historicalOnly vẫn retired.
Giữ 6 đơn completed thiếu CompletedAt và loại khỏi báo cáo doanh thu theo ngày.

Chi tiết/hash: SOURCE_MANIFEST.json. Trong máy phát triển, artifacts/test-result.json và
artifacts/installed-result.json lưu kết quả máy đọc được; artifacts không thuộc bộ nộp.
Tên, mật khẩu, thông tin liên hệ và nội dung riêng tư của claims/history không xuất vào bộ bài học.
Không thay hay tạo lại `.rar` cũ; bộ mới nằm trong thư mục hqtcdsl-sql.

## Cách chạy lại và giới hạn

```powershell
node .\tools\test-study.cjs
node .\tools\test-study.cjs --bundle --sqlcmd
```

Mỗi lượt tạo database mới `TechMobile_SQLStudy_Test_<UUID>`, đánh marker và chỉ dọn database
có đúng tên/marker do lượt đó tạo. Không test ghi vào TechMobile, V2 đã cài hoặc bài học cũ.
Không chạy build/test/lint toàn frontend vì không sửa ứng dụng hay dependencies.

Không tuyên bố đã có xác thực ngân hàng, SQL login/GRANT/DENY, idempotency operation log,
nhận trả/bán lại mới, backup .bak hoặc benchmark tải lớn. SQL applock toàn bài tuần tự hóa ghi;
các ca concurrency ở đây kiểm tính đúng đắn, không đo hiệu năng. SSMS được hỗ trợ bằng script GO
thông thường; kiểm chứng thực thi bằng driver và sqlcmd, không khẳng định đã bấm từng nút SSMS.

Đã dựng và xem trước hình ERD SVG bằng Chrome headless. Tài liệu giải thích rõ mô hình 3NF,
trạng thái nhập lịch sử, dữ liệu đã lược bỏ và giới hạn quyền owner sửa trực tiếp bảng.
Không commit/push vào repo website; giữ nguyên thay đổi db.json và file rar có sẵn từ trước.

## Kiểm chứng sau chuẩn hóa bố cục SQL

Đã định dạng 9 file SQL bàn giao (00 đến 08) theo mẫu được duyệt: thụt 4 dấu cách,
phân tách phần bằng dòng trống, tham số/danh sách cột xuống dòng, comment tiếng Việt có dấu.
Cập nhật generator procedures/seed và file tổng hợp để giữ bố cục thống nhất.

- Đối chiếu chuỗi token T-SQL (bỏ comment/khoảng trắng và chuẩn hóa chữ hoa từ khóa) với bản
  trước định dạng: không đổi câu lệnh, toán tử, biểu thức, literal, ID hay IMEI.
- Chạy lại bản `00_all.sql` qua sqlcmd trên database thử mới: 15 bảng khớp toàn bộ hash dữ liệu,
  8 procedures, 3 functions, 3 triggers đều bật; **13/13 nhóm nghiệp vụ và 2/2 ca cạnh tranh đạt**.
- Guard chạy lại seed vẫn từ chối ghi đè; nguồn website giữ revision **7 → 7**.
- Bộ kiểm thử đã dọn đúng database fixture có marker. Không chạy file tạo/seed lên V2 đang dùng,
  không ALTER đối tượng trong database website hoặc database bài học hiện hành.
- ScriptDom của SSMS chỉ cung cấp bố cục tham chiếu. Token đầu ra giữ từ bản gốc và được parser
  kiểm tra lại; không thêm AS/INNER hay tự thay biểu thức theo code mà thư viện sinh.

Các chẩn đoán và dữ liệu literal đang có được giữ nguyên; yêu cầu tiếng Việt áp dụng cho comment `--`.
Bản trước sửa và kết quả kiểm tra bố cục nằm trong artifacts, không thuộc bộ nộp.


## Tách thành repository độc lập

Thư mục bài học đổi tên thành hqtcdsl-sql. Công cụ Node dùng module kết nối riêng trong tools,
không require backend website; package.json khai báo các driver tùy chọn cho máy clone mới.
Các file SQL giữ nguyên và chạy độc lập bằng SSMS. Kiểm thử không bắt buộc có database nguồn;
nếu nguồn hiện diện thì chỉ đọc revision để đối chiếu. Sau khi tách, đã chạy lại 13/13 nhóm
nghiệp vụ, 2/2 ca cạnh tranh và đối chiếu đủ 15 bảng; nguồn TechMobile vẫn revision 7.
Artifacts, node_modules, database backup và file môi trường được loại khỏi Git.
