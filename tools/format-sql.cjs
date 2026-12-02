// Formatting only: ScriptDom supplies whitespace; the original SQL tokens supply every statement/value.
const fs=require('node:fs');const path=require('node:path');const assert=require('node:assert/strict');
const {spawnSync}=require('node:child_process');const {createHash}=require('node:crypto');
const root=path.resolve(__dirname,'..');
const comments=new Map([
 ['SQL Server 2016 SP1+, khuyen nghi 2022. SSMS F5, khong can SQLCMD Mode.','SQL Server 2016 SP1 trở lên, khuyến nghị 2022. Chạy F5 trong SSMS, không cần chế độ SQLCMD.'],
 ['V2 moi; khong xoa database bai hoc cu, khong ghi TechMobile.','Tạo bài học V2 riêng; không xóa database bài học cũ, không ghi vào TechMobile.'],
 ['SSMS gui cac batch sau loi: khong cho chung ghi tiep.','Chặn các lô lệnh phía sau nếu SSMS tiếp tục gửi sau lỗi.'],
 ['Mot dong nhap = mot may; SKU o Device, khong lap SKU tren dong nhap.','Mỗi dòng nhập tương ứng một máy; SKU nằm ở Device, không lặp SKU trên dòng nhập.'],
 ['Chi nguon cu cho phep thieu moc; khong lay CreatedAt thay CompletedAt.','Chỉ dữ liệu nguồn cũ được thiếu mốc; không lấy CreatedAt thay cho CompletedAt.'],
 ['Bao toan moi lan ban; chi unique DeviceId cho phan bo HIEN HANH.','Bảo toàn mọi lần bán; chỉ yêu cầu DeviceId duy nhất trong các phân bổ hiện hành.'],
 ['Sequence khong lien tuc va khong hoan lai khi rollback; ma moi van 13 chu so.','Sequence không liên tục và không hoàn lại khi rollback; mã mới vẫn gồm 13 chữ số.'],
 ['F1. San ban = may available - phan giu cho chua duoc gan may.','Tồn sẵn bán = số máy available - số lượng giữ chỗ chưa được gán máy.'],
 ['F2. Gia thoa thuan khong thay doi khi sua gia catalog.','Giá thỏa thuận không thay đổi khi sửa giá trong danh mục sản phẩm.'],
 ['F3. Kiem dung may/lan ban, khoang [bat dau,het han); truyen ngay de test duoc.','Kiểm tra đúng máy và lần bán trong khoảng [bắt đầu, hết hạn); truyền thời điểm để kiểm thử được.'],
 ['T1: tap inserted/deleted, khong gia dinh chi mot dong.','Kiểm tra toàn bộ tập inserted/deleted, không giả định chỉ có một dòng.'],
 ['UQ_Claim_Open bao ve hai phieu dang mo cung quyen bao hanh.','UQ_Claim_Open ngăn hai phiếu đang mở cho cùng một quyền bảo hành.'],
 ['8 procedures. Caller tin cay; ActorId/CustomerId khong phai co che dang nhap.','Bộ gồm 8 thủ tục; ActorId/CustomerId do bên gọi tin cậy cung cấp, không thay thế đăng nhập.'],
 ['Moi procedure so huu transaction, tu choi transaction ngoai; khong COMMIT cua caller.','Mỗi thủ tục sở hữu giao dịch riêng và từ chối giao dịch ngoài; không COMMIT giao dịch của bên gọi.'],
 ['GENERATED FROM TechMobile, READ-ONLY snapshot. No website connection needed to execute this file.','Dữ liệu trích từ bản đọc nhất quán của TechMobile; chạy file này không cần kết nối website.'],
 ['Khoi tao lich su goc: tam tat 3 trigger CHI trong transaction nay.','Khởi tạo lịch sử gốc: chỉ tạm tắt 3 trigger trong giao dịch nạp dữ liệu này.'],
 ['Destructive business tests: ONLY a fresh owned fixture, created by tools/test-study.cjs.','Kiểm thử có ghi dữ liệu: chỉ chạy trên database thử mới do tools/test-study.cjs tạo.'],
 ['This guard prevents writes if someone opens the file directly on the lesson database.','Chốt kiểm tra này ngăn ghi nếu mở nhầm file vào database bài học đang sử dụng.'],
 ['Remove one unassigned source device ONLY in the disposable fixture, then receive the SAME real source IMEI.','Chỉ trong database thử sẽ xóa: bỏ một máy nguồn chưa phân bổ, rồi nhập lại đúng IMEI nguồn đó.'],
 ['No new product, IMEI or made-up historical receipt is included in the delivered seed.','Dữ liệu mẫu bàn giao không thêm sản phẩm, IMEI hoặc phiếu nhập lịch sử tự dựng.'],
 ['COD uses the same source products and customer; no additional fabricated catalog.','Luồng COD dùng sản phẩm và khách hàng từ nguồn; không bổ sung danh mục giả.'],
 ['1. Catalog nguon va ton theo SKU (khong gop nham RAM/dung luong/mau).','1. Danh mục nguồn và tồn theo SKU; phân biệt đúng RAM, dung lượng và màu.'],
 ['2. Don: gia da chot, giam gia nguon; NULL ngay khong duoc doi sang ngay gia.','2. Đơn hàng: giữ giá đã chốt và giảm giá nguồn; ngày NULL không được thay bằng ngày tự dựng.'],
 ['3. Tra mot IMEI hoac de NULL xem moi may: giu moi lan ban, ke ca historical backfill.','3. Tra một IMEI hoặc để NULL xem mọi máy; giữ mọi lần bán và phần bổ sung lịch sử.'],
 ['4. Phieu va lich su sua chua. NULL noi dung nguon la da luoc bo thong tin rieng tu.','4. Phiếu và lịch sử sửa chữa; nội dung nguồn NULL là đã lược bỏ thông tin riêng tư.'],
 ['5. Doanh thu theo ngay Viet Nam: chi completed co CompletedAt; loai don huy.','5. Doanh thu theo ngày Việt Nam: chỉ tính đơn completed có CompletedAt, loại đơn hủy.'],
 ['6. Minh chung so bang, procedures, functions, triggers va index bo sung.','6. Kiểm kê các bảng, thủ tục, hàm, trigger và chỉ mục bổ sung.'],
 ['Thuc hanh tuong tac tren database bai hoc. Mac dinh KHONG ghi.','Thực hành tương tác trên database bài học; mặc định không ghi dữ liệu.'],
 ['Doi thanh 1 khi muon tao don/bao hanh THUC HANH trong bai hoc.','Đổi thành 1 khi muốn tạo đơn và bảo hành thực hành trong bài học.'],
 ['A. Nhap kho: tuy chon, chi nhap IMEI hop le chua co trong bai hoc. Khong tu sinh IMEI.','A. Nhập kho tùy chọn: chỉ nhận IMEI hợp lệ chưa có trong bài học; không tự sinh IMEI.'],
 ['B. Dat hang: dung dung SKU iPhone va tai khoan ID tu nguon.','B. Đặt hàng: dùng đúng SKU iPhone và mã tài khoản từ nguồn.'],
 ['C. Giao hang: chay dung thu tu, khach xac nhan o buoc cuoi.','C. Giao hàng: chạy đúng thứ tự; khách hàng xác nhận ở bước cuối.'],
 ['D. Bao hanh: phieu thuc hanh moi, khong mo lai phieu lich su da tra cua nguon.','D. Bảo hành: tạo phiếu thực hành mới, không mở lại phiếu lịch sử đã trả của nguồn.']
]);
const titles={
 '01_schema.sql':'KHỞI TẠO CƠ SỞ DỮ LIỆU, BẢNG VÀ RÀNG BUỘC',
 '02_functions.sql':'CÁC HÀM XỬ LÝ NGHIỆP VỤ',
 '03_triggers.sql':'CÁC TRIGGER KIỂM SOÁT TOÀN VẸN DỮ LIỆU',
 '04_procedures.sql':'CÁC THỦ TỤC XỬ LÝ NGHIỆP VỤ',
 '05_sample_data.sql':'NẠP DỮ LIỆU MẪU TỪ PROJECT',
 '06_tests.sql':'KIỂM THỬ NGHIỆP VỤ TRÊN DATABASE THỬ RIÊNG',
 '07_queries.sql':'CÁC TRUY VẤN MINH HỌA',
 '08_demo.sql':'THỰC HÀNH BỐN LUỒNG NGHIỆP VỤ'
};
const objects={
 fn_AvailableStock:'HÀM: TÍNH TỒN SẴN BÁN THEO PHIÊN BẢN',fn_OrderTotal:'HÀM: TÍNH TỔNG TIỀN ĐƠN HÀNG',fn_IsWarrantyValid:'HÀM: KIỂM TRA QUYỀN BẢO HÀNH TẠI MỘT THỜI ĐIỂM',
 tr_OrderRules:'TRIGGER: KIỂM TRA QUY TẮC ĐƠN HÀNG',tr_AllocationRules:'TRIGGER: KIỂM TRA PHÂN BỔ IMEI',tr_WarrantyClaimRules:'TRIGGER: KIỂM TRA PHIẾU BẢO HÀNH',
 usp_ReceiveStock:'THỦ TỤC: NHẬP KHO',usp_PlaceOrder:'THỦ TỤC: ĐẶT HÀNG',usp_ConfirmOrder:'THỦ TỤC: XÁC NHẬN ĐƠN VÀ PHÂN BỔ MÁY',usp_ShipOrder:'THỦ TỤC: XUẤT GIAO ĐƠN HÀNG',usp_DeliverOrder:'THỦ TỤC: GHI NHẬN GIAO THÀNH CÔNG',usp_CompleteOrder:'THỦ TỤC: HOÀN THÀNH ĐƠN HÀNG',usp_CreateWarrantyClaim:'THỦ TỤC: TIẾP NHẬN BẢO HÀNH',usp_UpdateWarrantyClaim:'THỦ TỤC: CẬP NHẬT QUÁ TRÌNH BẢO HÀNH'
};
const keywords=new Set(('use go create database table type function procedure trigger sequence as begin end try catch if else while return returns select from where group by order having join left right full outer inner cross apply on and or not null is in exists between then when case set declare insert into values update delete default primary key foreign references unique check collate constraint with after before for output readonly exec execute throw raiserror commit rollback tran transaction open close deallocate fetch next value start increment minvalue maxvalue no cycle local fast_forward cursor only distinct top sum count count_big coalesce convert isnull ascii substring datalength len ltrim rtrim newid sysutcdatetime dateadd datefromparts bigint int smallint bit char varchar nvarchar decimal datetime2 uniqueidentifier enable disable asc desc include off ansi_nulls quoted_identifier ansi_padding ansi_warnings concat_null_yields_null arithabort numeric_roundabort nocount xact_abort noexec partition index union except all').split(/\s+/));
function isComment(t){return /Comment/.test(t.type);}
function key(t){let s=t.text;if(/StringLiteral|Binary|Numeric|Integer|Real/.test(t.type))return t.type+':'+s;const l=s.toLowerCase();return ({tran:'transaction',exec:'execute',proc:'procedure'})[l]||l;}
function signature(tokens){return tokens.filter(t=>!isComment(t)).map(key);}
function align(a,b){
 const n=a.length,m=b.length,v=new Map([[1,0]]),trace=[];
 for(let d=0;d<=n+m;d++){
  if(d>3500)throw Error('Unexpected token rewrite in layout reference');trace.push(new Map(v));
  for(let k=-d;k<=d;k+=2){let x;if(k===-d||(k!==d&&(v.get(k-1)??-1)<(v.get(k+1)??-1)))x=v.get(k+1)??0;else x=(v.get(k-1)??0)+1;let y=x-k;while(x<n&&y<m&&key(a[x])===key(b[y])){x++;y++;}v.set(k,x);
   if(x>=n&&y>=m){const map=new Map();x=n;y=m;for(let z=d;z>=0;z--){const prev=trace[z],q=x-y;const pk=q===-z||(q!==z&&(prev.get(q-1)??-1)<(prev.get(q+1)??-1))?q+1:q-1;const px=prev.get(pk)??0,py=px-pk;while(x>px&&y>py){map.set(x-1,y-1);x--;y--;}if(z>0){if(x===px)y--;else x--;}}return map;}
  }
 }
 throw Error('No token alignment');
}
function translate(text){const raw=text.replace(/^--\s?/,'').trim();if(comments.has(raw))return '-- '+comments.get(raw);const empty=raw.match(/^(Supplier|PurchaseReceipt|ReceiptLine): nguon khong co du lieu; giu rong\.$/);if(empty)return '-- '+empty[1]+': nguồn không có dữ liệu, giữ bảng rỗng.';if(!raw||/^=+$/.test(raw)||/[\u00c0-\u1ef9]/.test(raw))return '--'+(raw?' '+raw:'');throw Error('Untranslated comment: '+raw);}
function header(s){return ['-- ============================================================','-- '+s,'-- ============================================================'].join('\n');}
function render(model,file){
 const layoutTitles=new Set([...Object.values(titles),...Object.values(objects)]);
 const orig=model.original.filter(t=>{if(!isComment(t))return true;const raw=t.text.replace(/^--\s?/,'').trim();return raw!==''&&!/^=+$/.test(raw)&&!layoutTitles.has(raw)&&!raw.startsWith('BẢNG: ')&&!raw.startsWith('ĐỐI TƯỢNG: ');}),src=orig.filter(t=>!isComment(t)),gen=model.generated.filter(t=>!isComment(t)),map=align(src,gen);
 const lineIndent=new Map();for(const t of gen)if(!lineIndent.has(t.line))lineIndent.set(t.line,t.column-1);
 const prefixes=new Map(),before=new Map(),pairs=new Map(),stack=[];for(let i=0;i<src.length;i++){if(src[i].text==='(')stack.push(i);if(src[i].text===')'){const o=stack.pop();pairs.set(o,i);}}
 // Comments remain before the same original token; never move a comment into a string literal.
 let at=0;for(const t of orig){if(isComment(t)){const list=before.get(at)||[];list.push(translate(t.text));before.set(at,list);}else at++;}
 for(let i=0;i<src.length;i++)if(src[i].text.toUpperCase()==='CREATE'&&['FUNCTION','PROCEDURE','TRIGGER','TABLE','TYPE','SEQUENCE'].includes(src[i+1]?.text.toUpperCase())){
  let name='';for(let j=i+2;j<Math.min(i+7,src.length);j++)if(objects[src[j].text])name=src[j].text;
  const title=objects[name]||((src[i+1].text.toUpperCase()==='TABLE'?'BẢNG: ':'ĐỐI TƯỢNG: ')+src.slice(i+2,i+5).map(t=>t.text).join(''));const list=before.get(i)||[];const description=list.filter(c=>!c.includes('===='));before.set(i,[['-- ============================================================','-- '+title,...(description.length?['--',...description]:[]),'-- ============================================================'].join('\n')]);
 }
 const blocks=new Map(),blockStack=[];
 for(let i=0;i<src.length;i++){const word=src[i].text.toUpperCase();if(word==='CASE')blockStack.push({i,kind:'case'});else if(word==='BEGIN'&&!['TRAN','TRANSACTION'].includes(src[i+1]?.text.toUpperCase()))blockStack.push({i,kind:'block'});else if(word==='END'){const last=blockStack.pop();if(last?.kind==='block')blocks.set(last.i,i);}}
 const special=new Map(),caseStack=[],longCases=new Map();
 for(let i=0;i<src.length;i++){if(src[i].text.toUpperCase()==='CASE')caseStack.push(i);else if(src[i].text.toUpperCase()==='END'&&caseStack.length){const start=caseStack.pop();if(src.slice(start,i+1).map(t=>t.text).join(' ').length>140)longCases.set(start,i);}}

 for(let i=0;i<src.length;i++){
  const word=src[i].text.toUpperCase();
  if(word==='CROSS'&&['APPLY','JOIN'].includes(src[i+1]?.text.toUpperCase()))special.set(i,{kind:'cross'});
  if(word==='CREATE'&&['FUNCTION','PROCEDURE'].includes(src[i+1]?.text.toUpperCase())){
   if(src[i+1].text.toUpperCase()==='FUNCTION'){const open=i+5;if(src[open]?.text==='(')special.set(open,{kind:'function-params',end:pairs.get(open)});}
   else{let start=i+5,end=start;while(end<src.length&&src[end].text.toUpperCase()!=='AS')end++;if(src[start]?.text.startsWith('@'))special.set(start,{kind:'procedure-params',end});}
  }
  if(word==='INSERT'&&!['AS',','].includes(src[i+1]?.text.toUpperCase())){
   let end=i+1,depth=0,columnOpen=null,values=null;
   for(;end<src.length&&!(src[end].text===';'&&depth===0);end++){
    if(src[end].text==='('){if(columnOpen===null&&end<=i+4)columnOpen=end;depth++;}
    if(src[end].text===')')depth--;
    if(src[end].text.toUpperCase()==='VALUES'&&depth===0){values=end;break;}
    if(src[end].text.toUpperCase()==='SELECT'&&depth===0)break;
   }
   if(columnOpen!==null||values!==null)special.set(i,{kind:'insert',end:values??end,columnOpen,columnEnd:pairs.get(columnOpen),values});
  }
  if(word==='DECLARE'&&src[i+1]?.text.startsWith('@')){let end=i+1,depth=0,multiple=false;for(;end<src.length&&!(src[end].text===';'&&depth===0);end++){if(src[end].text==='(')depth++;if(src[end].text===')')depth--;if(src[end].text===','&&depth===0)multiple=true;}if(multiple)special.set(i,{kind:'declare',end});}
  if(['EXEC','EXECUTE'].includes(word)){let end=i+1,depth=0,args=[];for(;end<src.length&&!(src[end].text===';'&&depth===0);end++){if(src[end].text==='(')depth++;if(src[end].text===')')depth--;if(depth===0&&src[end].text.startsWith('@')&&src[end+1]?.text==='=')args.push(end);}if(args[0]===i+1)args.shift();if(args.length)special.set(i,{kind:'exec',end,args});}
 }
 let out=header(titles[file]||'MÃ SQL BÀI HỌC')+'\n\n',prevGen=-1,lineStart=true,currentIndent=0,lastToken='',frames=[],blockFrames=[],caseFrames=[];
 const emitNewline=(indent,blank=false)=>{out=out.replace(/[ \t]+$/,'').replace(/\n+$/,'')+'\n'+(blank?'\n':'')+' '.repeat(Math.max(0,indent));lineStart=true;currentIndent=Math.max(0,indent);};
 const add=(s)=>{out+=s;lineStart=false;};
 for(let i=0;i<src.length;i++){
  const t=src[i],j=map.get(i),g=j===undefined?null:gen[j];let newline=false,indent=currentIndent;if(special.get(i)?.kind==='procedure-params')prefixes.set(i,4);
  if(g&&prevGen>=0&&g.line>gen[prevGen].line){newline=true;indent=Math.floor((lineIndent.get(g.line)||0)/4)*4+(blockFrames[blockFrames.length-1]?.delta||0);}
  if(blocks.has(i)){const desired=blockFrames.length*4;blockFrames.push({end:blocks.get(i),delta:desired-(g?(lineIndent.get(g.line)||0):desired)});newline=true;indent=desired;}
  const frame=frames[frames.length-1];if(newline&&frame&&i<frame.end){indent=Math.max(frame.anchor,Math.round(((lineIndent.get(g.line)||0)+frame.delta)/4)*4);if(['AND','OR'].includes(t.text.toUpperCase()))indent=frame.anchor+4;}
  if(special.get(i)?.kind==='cross'){newline=true;indent=frames[frames.length-1]?.anchor??indent;}
  if(prefixes.has(i)){newline=true;indent=prefixes.get(i);}
  if(t.text.toUpperCase()==='GO'){emitNewline(0);add('GO');emitNewline(0,true);prevGen=j??prevGen;lastToken='GO';continue;}
  if(lastToken===';'){newline=true;indent=frames.length?frames[frames.length-1].anchor:Math.max(0,indent);}
  if(before.has(i)){const commentIndent=t.text.toUpperCase()==='END'?indent+4:indent;emitNewline(commentIndent,true);const list=before.get(i);for(let c=0;c<list.length;c++){add(list[c]);emitNewline(c===list.length-1?indent:commentIndent,c===list.length-1&&list[c].endsWith('===='));}newline=false;}
  if(newline)emitNewline(indent,lastToken==='GO'||(lastToken===';'&&!['SET','FETCH','CLOSE','DEALLOCATE','END'].includes(t.text.toUpperCase())));
  const caseFrame=caseFrames[caseFrames.length-1];
  if(caseFrame&&i<=caseFrame.end&&['WHEN','ELSE'].includes(t.text.toUpperCase()))emitNewline(caseFrame.indent+4);
  if(caseFrame&&caseFrame.end===i)emitNewline(caseFrame.indent);
  const value=keywords.has(t.text.toLowerCase())?t.text.toUpperCase():t.text;
  const tight=['.',',',';',')'].includes(value)||lastToken==='.'||lastToken==='(';
  const openTight=value==='('&&/[A-Za-z0-9_\]@]$/.test(lastToken)&&!['IN','VALUES','AND','OR','BY','WHERE','SELECT','WHEN','THEN','ELSE','ON','FROM','HAVING','AS'].includes(lastToken.toUpperCase());
  const operatorTight=['<','>','!'].includes(lastToken)&&(['='].includes(value)||(lastToken==='<'&&value==='>'));
  if(!lineStart&&!tight&&!openTight&&!operatorTight)out+=' ';
  add(value);
  if(longCases.has(i)){const base=currentIndent;caseFrames.push({end:longCases.get(i),indent:base});}
  if(value==='('&&longCases.has(i+1)){prefixes.set(i+1,currentIndent+4);prefixes.set(pairs.get(i),currentIndent);}
  if(value==='THEN'&&longCases.has(i+1))prefixes.set(i+1,(caseFrames[caseFrames.length-1]?.indent??currentIndent)+8);
  if(caseFrames[caseFrames.length-1]?.end===i)caseFrames.pop();
  const spec=special.get(i);
  if(spec){
   const base=currentIndent,level=spec.kind==='procedure-params'?4:base+4;
   if(spec.kind==='function-params'){prefixes.set(i+1,base+4);prefixes.set(spec.end,base);}
   if(spec.kind==='procedure-params'){prefixes.set(spec.end,0);}
   if(spec.kind==='declare')prefixes.set(i+1,base+4);
   if(spec.kind==='exec')for(const arg of spec.args)prefixes.set(arg,base+4);
   if(spec.kind==='insert'){
    if(spec.columnOpen!==null){prefixes.set(spec.columnOpen+1,base+4);prefixes.set(spec.columnEnd,base);for(let z=spec.columnOpen+1;z<spec.columnEnd;z++)if(src[z].text===',')prefixes.set(z+1,base+4);}
    if(spec.values!==null){prefixes.set(spec.values,base);prefixes.set(spec.values+1,base+4);let dep=0;for(let z=spec.values+1;z<src.length;z++){if(src[z].text===';'&&dep===0)break;if(src[z].text==='(')dep++;if(src[z].text===')')dep--;if(src[z].text===','&&dep===0)prefixes.set(z+1,base+4);}}
   }
   let depth=0;const start=spec.kind==='function-params'?i+1:i;
   for(let z=start;z<spec.end;z++){if(src[z].text==='(')depth++;if(src[z].text===')')depth--;if(src[z].text===','&&depth===0)prefixes.set(z+1,level);}
  }
  if(value.toUpperCase()==='CREATE'&&src[i+1]?.text.toUpperCase()==='PROCEDURE')prefixes.set(i+5,4);
  if(value.toUpperCase()==='SELECT'&&src[i+1]?.text.toUpperCase()==='COALESCE'&&src[i+3]?.text==='('&&src[i+4]?.text.toUpperCase()==='SELECT')prefixes.set(i+1,currentIndent+4);
  if(value==='('&&src[i-1]?.text.toUpperCase()==='COALESCE'&&src[i+1]?.text==='('&&src[i+2]?.text.toUpperCase()==='SELECT'){
   const end=pairs.get(i),base=currentIndent;prefixes.set(i+1,base+4);prefixes.set(end,base);if(src[end+1]?.text==='-')prefixes.set(end+1,base);let dep=0;for(let z=i+1;z<end;z++){if(src[z].text==='(')dep++;if(src[z].text===')')dep--;if(src[z].text===','&&dep===0)prefixes.set(z+1,base+4);}
  }
  if(blockFrames[blockFrames.length-1]?.end===i)blockFrames.pop();
  if(value==='('&&src[i+1]?.text.toUpperCase()==='SELECT'){
   const next=gen[map.get(i+1)];const anchor=currentIndent+4;frames.push({end:pairs.get(i),anchor,delta:anchor-(next?next.column-1:anchor)});prefixes.set(i+1,anchor);prefixes.set(pairs.get(i),currentIndent);
  }
  if(value===')'&&frames[frames.length-1]?.end===i)frames.pop();
  if(j!==undefined)prevGen=j;lastToken=value;
 }
 if(before.has(src.length)){emitNewline(0,true);add(before.get(src.length).join('\n'));}
 out=out.split('\n').map(line=>line.trimEnd()).join('\n').replace(/\n{4,}/g,'\n\n\n').trim()+'\n';
 // Keep the opening parenthesis of function declarations on their name line.
 out=out.replace(/(CREATE FUNCTION [^\n]+)\n\s*\(/g,'$1(');
 // Join clauses stay on one line with their table and ON condition.
 out=out.replace(/^(\s*)(LEFT JOIN|RIGHT JOIN|FULL JOIN|INNER JOIN|JOIN)\s*\n\s*([^\n]+)\n\s*ON ([^\n]+)$/gm,(_m,spaces,join,table,on)=>spaces+join+' '+table+' ON '+on);

 let froms=[],conditions=[];
 out=out.split('\n').map(line=>{
  const trimmed=line.trimStart();let indent=line.length-trimmed.length;
  if(trimmed.startsWith('--')||!trimmed)return line;
  if(trimmed==='GO'){froms=[];conditions=[];return line;}
  if(trimmed.startsWith(')')){froms=froms.filter(n=>n<indent);conditions=conditions.filter(n=>n<indent);}
  if(/^FROM\s/.test(trimmed)){froms=froms.filter(n=>n<indent);froms.push(indent);conditions=conditions.filter(n=>n<indent);}
  if(/^(?:LEFT JOIN|RIGHT JOIN|FULL JOIN|INNER JOIN|JOIN|CROSS APPLY|CROSS JOIN)\b/.test(trimmed)&&froms.length){indent=froms[froms.length-1];if(trimmed.includes(' ON ')){conditions=conditions.filter(n=>n<indent);conditions.push(indent);}}
  if(/^WHERE\s/.test(trimmed)){conditions=conditions.filter(n=>n<indent);conditions.push(indent);}
  if(/^(?:AND|OR)\s/.test(trimmed)&&conditions.length&&indent>conditions[conditions.length-1])indent=conditions[conditions.length-1]+4;
  const result=' '.repeat(indent)+trimmed;
  if(trimmed.endsWith(';')){froms=[];conditions=[];}
  return result;
 }).join('\n');
 return out;
}
function modelFor(sql){
 const dir=path.join(root,'artifacts/format-work');fs.mkdirSync(dir,{recursive:true});const input=path.join(dir,'input.sql'),output=path.join(dir,'layout.json');fs.writeFileSync(input,sql);
 const r=spawnSync('powershell.exe',['-NoProfile','-ExecutionPolicy','Bypass','-File',path.join(__dirname,'sql-layout.ps1'),'-InputPath',input,'-OutputPath',output],{windowsHide:true,encoding:'utf8',timeout:60000});if(r.status!==0)throw Error(r.stderr||r.stdout||'ScriptDom formatter failed');return JSON.parse(fs.readFileSync(output,'utf8'));
}
function formatSql(sql,file){const model=modelFor(sql);const formatted=render(model,file);const after=modelFor(formatted);assert.deepEqual(signature(after.original),signature(model.original),'Formatting changed SQL tokens: '+file);return formatted;}
function main(){const files=fs.readdirSync(root).filter(f=>/^0[1-8]_.*\.sql$/.test(f));const report=[];for(const file of files){const p=path.join(root,file),before=fs.readFileSync(p,'utf8');const text=formatSql(before,file);fs.writeFileSync(p,text,'utf8');report.push({file,sqlTokensPreserved:true,sha256:createHash('sha256').update(text).digest('hex')});console.log('Formatted '+file+'; SQL tokens unchanged.');}fs.writeFileSync(path.join(root,'artifacts/format-result.json'),JSON.stringify(report,null,2)+'\n');}
if(require.main===module)main();
module.exports={formatSql,signature,modelFor};
