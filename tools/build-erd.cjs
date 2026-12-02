const fs=require('node:fs');const path=require('node:path');
const root=path.resolve(__dirname,'..');const w=320,h=174;
const nodes={
 User:[35,90,'User',['PK UserId (13 chữ số)','Role, IsActive','FullName (đã lược bỏ)']],
 Brand:[35,370,'Brand',['PK BrandName','Tên hãng gốc']],
 Category:[35,610,'Category',['PK CategoryId','Name']],
 Supplier:[35,890,'Supplier',['PK SupplierId','Name, IsActive']],
 SalesOrder:[455,90,'SalesOrder',['PK OrderId; FK CustomerId','Status, PaymentMethod/Status','Các mốc ngày, DiscountAmount']],
 Product:[455,370,'Product',['PK ProductId','FK BrandName, CategoryId','Name, IsActive']],
 PurchaseReceipt:[455,890,'PurchaseReceipt',['PK ReceiptId','FK SupplierId?, ReceivedBy','ReceivedAt, Note']],
 OrderLine:[875,90,'OrderLine',['PK OrderLineId (UUID)','FK OrderId, (ProductId,VariantId)','Quantity, giá/thời hạn đã chốt']],
 Variant:[875,370,'Variant',['PK (ProductId,VariantId)','FK ProductId','Color, RamGB, StorageGB, giá']],
 ReceiptLine:[875,890,'ReceiptLine',['PK ReceiptLineId (UUID)','FK ReceiptId','UnitCostAtReceipt']],
 DeviceAllocation:[1295,90,'DeviceAllocation',['PK AllocationId (UUID)','FK OrderLineId, DeviceId','IsCurrent, Evidence, CostSnapshot']],
 Device:[1295,370,'Device',['PK DeviceId; UK IMEI','FK (ProductId,VariantId), ReceiptLineId?','Status, vốn, Origin, HistoricalOnly']],
 Warranty:[1295,890,'Warranty',['PK WarrantyId','FK/UK AllocationId','StartedAt, ExpiresAt, Status']],
 WarrantyClaim:[875,1190,'WarrantyClaim',['PK ClaimId; FK WarrantyId, ReceivedBy','Status, ReceivedAt, ReportedIssue','Tối đa 1 phiếu đang mở/quyền']],
 WarrantyClaimHistory:[455,1190,'WarrantyClaimHistory',['PK HistoryId; FK ClaimId, ActorId','UK (ClaimId,StepNumber)','Status, OccurredAt, Note']]
};
const edges=[['User','SalesOrder','1 : N'],['Brand','Product','1 : N'],['Category','Product','1 : N'],['Product','Variant','1 : N'],['Supplier','PurchaseReceipt','0..1 : N'],['PurchaseReceipt','ReceiptLine','1 : N'],['Variant','Device','1 : N'],['SalesOrder','OrderLine','1 : N'],['OrderLine','DeviceAllocation','1 : N'],['Device','DeviceAllocation','1 : N lịch sử'],['ReceiptLine','Device','0..1 : 0..1'],['DeviceAllocation','Warranty','1 : 0..1'],['Warranty','WarrantyClaim','1 : N'],['WarrantyClaim','WarrantyClaimHistory','1 : N'],['Variant','OrderLine','1 : N'],['User','PurchaseReceipt','người nhận'],['User','WarrantyClaim','người nhận'],['User','WarrantyClaimHistory','người xử lý']];
const escape=s=>s.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;');
let svg=`<svg xmlns="http://www.w3.org/2000/svg" width="1700" height="1480" viewBox="0 0 1700 1480"><defs><marker id="arrow" markerWidth="9" markerHeight="9" refX="8" refY="4.5" orient="auto"><path d="M0,0 L9,4.5 L0,9 Z" fill="#46637e"/></marker></defs><rect width="1700" height="1480" fill="#f6f8fb"/><g font-family="Segoe UI,Arial,sans-serif"><text x="35" y="38" font-size="26" font-weight="700" fill="#153a5a">TechMobile SQL Study — 15 bảng / 4 luồng</text><text x="35" y="65" font-size="15" fill="#43576c">Nhập kho · Đặt hàng · Giao hàng · Bảo hành  |  PK: khóa chính; FK: khóa ngoại; UK: duy nhất; ?: cho phép NULL</text>`;
// Draw relationships behind cards; labels in gutters keep the table fields readable.
for(let i=0;i<edges.length;i++){
 const [a,b,label]=edges[i];const [ax,ay]=nodes[a],[bx,by]=nodes[b];let d,lx,ly;
 if(ay===by){const right=bx>ax;const start=right?ax+w:ax;const end=right?bx:bx+w;const y=ay+h/2;d=`M${start},${y} L${end},${y}`;lx=(start+end)/2;ly=y-8;}
 else if(ax===bx){const x=ax+w/2;const down=by>ay;const sy=down?ay+h:ay;const ey=down?by:by+h;if(Math.abs(ay-by)>500){const gutter=ax+w+35;d=`M${ax+w},${ay+h/2} H${gutter} V${by+h/2} H${bx+w}`;lx=gutter-6;ly=(ay+by+h)/2;}else{d=`M${x},${sy} V${ey}`;lx=x+7;ly=(sy+ey)/2;}}
 else{const right=bx>ax;const sx=right?ax+w:ax;const ex=right?bx:bx+w;const sy=ay+h*.72;const ey=by+h*.72;const mx=right?sx+24+(i%3)*12:sx-24-(i%3)*12;d=`M${sx},${sy} H${mx} V${ey} H${ex}`;lx=mx+5;ly=(sy+ey)/2;}
 const actor=i>=15;svg+=`<path d="${d}" fill="none" stroke="${actor?'#9aa8b6':'#46637e'}" stroke-width="1.6" ${actor?'stroke-dasharray="5 4"':''} marker-end="url(#arrow)"/><text x="${lx}" y="${ly}" font-size="12" text-anchor="middle" fill="#314b65" paint-order="stroke" stroke="#f6f8fb" stroke-width="4">${actor?"":escape(label)}</text>`;
}
for(const [key,[x,y,title,lines]] of Object.entries(nodes)){
 const fill=['Supplier','PurchaseReceipt','ReceiptLine'].includes(key)?'#e7f2ed':key.startsWith('Warranty')?'#f1eafa':'#e6effa';
 svg+=`<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="10" fill="white" stroke="#b7c7d6"/><path d="M${x+10},${y} H${x+w-10} Q${x+w},${y} ${x+w},${y+10} V${y+44} H${x} V${y+10} Q${x},${y} ${x+10},${y}" fill="${fill}"/><text x="${x+15}" y="${y+29}" font-size="19" font-weight="600" fill="#153a5a">${title}</text>`;
 lines.forEach((line,j)=>svg+=`<text x="${x+15}" y="${y+76+j*29}" font-size="14" fill="#2e455b">${escape(line)}</text>`);
}
svg+='<text x="35" y="1440" font-size="15" fill="#43576c">Một máy có nhiều bằng chứng bán lịch sử; UNIQUE chỉ cho phân bổ hiện hành. Quan hệ optional và toàn bộ thuộc tính: xem DESIGN.md / 01_schema.sql.</text></g></svg>';
fs.writeFileSync(path.join(root,'ERD.svg'),svg);
