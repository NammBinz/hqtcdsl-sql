// Read-only export FROM the project. All generated artifacts stay in hqtcdsl-sql.
// SQL files remain standalone: running the lesson never connects to the project.
const fs=require('node:fs');const path=require('node:path');const {createHash}=require('node:crypto');
const {connect,sql}=require('./connection.cjs');
const root=path.resolve(__dirname,'..');
const {rowHash}=require('./common.cjs');
const {formatSql}=require('./format-sql.cjs');
const tables=['User','Brand','Category','Product','Variant','Supplier','PurchaseReceipt','ReceiptLine','Device','SalesOrder','OrderLine','DeviceAllocation','Warranty','WarrantyClaim','WarrantyClaimHistory'];
function uuid(text){const h=createHash('sha256').update(text).digest('hex').slice(0,32).split('');h[12]='5';h[16]='8';const s=h.join('');return `${s.slice(0,8)}-${s.slice(8,12)}-${s.slice(12,16)}-${s.slice(16,20)}-${s.slice(20)}`;}
function date(value){if(value==null||value==='')return null;if(!Number.isFinite(Date.parse(value)))throw Error('Invalid source timestamp');return new Date(value).toISOString().replace('Z','');}
function number(value){if(value==null)return null;const n=Number(value);if(!Number.isSafeInteger(n))throw Error('Invalid numeric source value');return n;}
function gb(value){const m=String(value).match(/^(\d+(?:\.\d+)?)\s*(GB|TB)$/i);if(!m)throw Error('Unrecognized source RAM/storage');return Number(m[1])*(m[2].toUpperCase()==='TB'?1024:1);}
const literal=v=>v==null?'NULL':typeof v==='number'?String(v):typeof v==='boolean'?(v?'1':'0'):"N'"+String(v).replace(/'/g,"''")+"'";
async function readSource(){
 const pool=await connect('TechMobile');const tx=new sql.Transaction(pool);let active=false;
 try{
  await tx.begin();active=true;
  await new sql.Request(tx).query("DECLARE @r int;EXEC @r=sys.sp_getapplock @Resource=N'TechMobile.Store.v1',@LockMode='Shared',@LockOwner='Transaction',@LockTimeout=30000;IF @r<0 THROW 52001,N'Source read lock failed.',1;");
  // Project User/Order projections intentionally omit passwords, usernames, contacts and addresses.
  const fields=['status','paymentMethod','paymentStatus','couponDiscount','createdAtIso','confirmedAt','shippedAt','deliveredAt','completedAt','paidAt','totalPrice'];
  const query=[
   'SELECT CONVERT(varchar(30),Revision) AS Revision FROM tm.StoreMeta WHERE Id=1',
   "SELECT Id,JSON_VALUE(DocumentJson,'$.role') role,JSON_VALUE(DocumentJson,'$.status') status FROM tm.Users",
   'SELECT DocumentJson FROM tm.Categories','SELECT Id,DocumentJson FROM tm.Products','SELECT ProductId,DocumentJson FROM tm.Variants',
   `SELECT Id,CustomerId,${fields.map(k=>`JSON_VALUE(DocumentJson,'$.${k}') AS [${k}]`).join(',')} FROM tm.Orders`,
   'SELECT OrderId,Position,DocumentJson FROM tm.OrderItems ORDER BY OrderId,Position','SELECT DocumentJson FROM tm.Devices','SELECT DeviceId,DocumentJson FROM tm.Assignments',
   'SELECT OrderId,ItemPosition,DocumentJson FROM tm.DeviceSnapshots','SELECT DocumentJson FROM tm.Warranties',`SELECT c.Id,JSON_VALUE(c.DocumentJson,'$.warrantyId') warrantyId,JSON_VALUE(c.DocumentJson,'$.status') status,JSON_VALUE(c.DocumentJson,'$.receivedAt') receivedAt,JSON_VALUE(c.DocumentJson,'$.receivedBy') receivedBy,(SELECT JSON_VALUE(h.value,'$.id') id,JSON_VALUE(h.value,'$.status') status,JSON_VALUE(h.value,'$.at') at,JSON_VALUE(h.value,'$.actorId') actorId FROM OPENJSON(c.DocumentJson,'$.history') h FOR JSON PATH) HistoryJson FROM tm.WarrantyClaims c`,
   'SELECT COUNT_BIG(*) n FROM tm.Suppliers','SELECT COUNT_BIG(*) n FROM tm.PurchaseReceipts'
  ].join(';');
  const sets=(await new sql.Request(tx).query(query)).recordsets;
  await tx.commit();active=false;
  const s={revision:Number(sets[0][0].Revision),users:sets[1].map(u=>({...u,id:u.Id})),categories:sets[2].map(r=>JSON.parse(r.DocumentJson)),products:sets[3].map(r=>({...JSON.parse(r.DocumentJson),variants:[]})),orders:sets[5].map(r=>({...r,id:r.Id,userId:r.CustomerId,items:[]})),devices:sets[7].map(r=>({...JSON.parse(r.DocumentJson),assignment:null})),warranties:sets[10].map(r=>JSON.parse(r.DocumentJson)),claims:sets[11].map(r=>({...r,id:r.Id,history:JSON.parse(r.HistoryJson)})),supplierCount:Number(sets[12][0].n),receiptCount:Number(sets[13][0].n)};
  for(const r of sets[4])s.products.find(p=>String(p.id)===r.ProductId).variants.push(JSON.parse(r.DocumentJson));
  for(const r of sets[6])s.orders.find(o=>String(o.id)===r.OrderId).items.push({...JSON.parse(r.DocumentJson),deviceSnapshots:[]});
  for(const r of sets[8])s.devices.find(d=>d.id===r.DeviceId).assignment=JSON.parse(r.DocumentJson);
  // OrderItems were selected in source Position order explicitly below on future schema changes.
  // Match source ItemPosition against the stored ordered source rows, never against UUID sorting.
  const sourceOrder=sets[6];
  for(const r of sets[9]){
   const items=sourceOrder.filter(i=>i.OrderId===r.OrderId);
   const src=items.find(i=>JSON.parse(i.DocumentJson).id===s.orders.find(o=>o.id===r.OrderId).items[r.ItemPosition]?.id);
   if(!src)throw Error('Missing source snapshot line');
   s.orders.find(o=>o.id===r.OrderId).items[r.ItemPosition].deviceSnapshots.push(JSON.parse(r.DocumentJson));
  }
  return s;
 }catch(e){if(active)await tx.rollback().catch(()=>{});throw e;}finally{await pool.close();}
}
function project(s){
 if(s.receiptCount||s.supplierCount)throw Error('Source now has receipts/suppliers. Review extraction mapping before refreshing; no invented receipt history.');
 const ps=s.products.filter(p=>/iphone/i.test(p.name));const pids=new Set(ps.map(p=>String(p.id)));
 const os=s.orders.filter(o=>o.items.length&&o.items.every(i=>pids.has(String(i.productId))));const oids=new Set(os.map(o=>String(o.id)));
 const excludedHolds=s.orders.filter(o=>!oids.has(String(o.id))&&['pending','confirmed'].includes(o.status)).flatMap(o=>o.items).filter(i=>pids.has(String(i.productId)));
 if(excludedHolds.length)throw Error('Excluded mixed orders hold iPhone stock; expand source closure first.');
 const ds=s.devices.filter(d=>pids.has(String(d.productId))&&(!d.assignment||oids.has(String(d.assignment.orderId))));
 const dids=new Set(ds.map(d=>d.id));const rows=Object.fromEntries(tables.map(t=>[t,[]]));
 rows.User=s.users.map(u=>({UserId:String(u.id),FullName:null,Role:u.role,IsActive:u.status==='active'}));
 rows.Brand=[...new Set(ps.map(p=>p.brand))].map(BrandName=>({BrandName}));
 rows.Category=s.categories.filter(c=>ps.some(p=>String(p.categoryId)===String(c.id))).map(c=>({CategoryId:String(c.id),Name:c.name}));
 for(const p of ps){rows.Product.push({ProductId:String(p.id),BrandName:p.brand,CategoryId:String(p.categoryId),Name:p.name,IsActive:p.status==='active'});
 for(const v of p.variants)rows.Variant.push({ProductId:String(p.id),VariantId:String(v.id),Color:v.color,RamGB:gb(v.ram||p.ram),StorageGB:gb(v.storage),SalePrice:number(v.price),WarrantyMonths:number(v.warrantyMonths),IsActive:v.status!=='inactive'});}
 rows.Device=ds.map(d=>({DeviceId:d.id,ProductId:String(d.productId),VariantId:String(d.variantId),ReceiptLineId:null,IMEI:d.imei,Status:d.status,ReceivedAt:date(d.receivedAt),PurchaseCost:number(d.purchaseCost),CostSource:d.purchaseCostSource?.type??null,Origin:d.origin,HistoricalOnly:!!d.historicalOnly}));
 for(const o of os){
  rows.SalesOrder.push({OrderId:String(o.id),CustomerId:String(o.userId),Status:o.status,PaymentMethod:o.paymentMethod,PaymentStatus:o.paymentStatus,DiscountAmount:number(o.couponDiscount),CreatedAt:date(o.createdAtIso),ConfirmedAt:date(o.confirmedAt),ShippedAt:date(o.shippedAt),DeliveredAt:date(o.deliveredAt),CompletedAt:date(o.completedAt),PaidAt:date(o.paidAt),IsImported:true});
  let gross=0;
  for(const i of o.items){
   rows.OrderLine.push({OrderLineId:i.id,OrderId:String(o.id),ProductId:String(i.productId),VariantId:String(i.variantId),Quantity:number(i.quantity),UnitPriceAtOrder:number(i.price),WarrantyMonthsAtOrder:number(i.warrantyMonths)});gross+=i.price*i.quantity;
   const linked=new Map((i.deviceSnapshots||[]).map(snap=>[snap.deviceId,snap]));
   for(const d of ds.filter(d=>d.assignment&&String(d.assignment.orderId)===String(o.id)&&d.assignment.orderItemId===i.id))if(!linked.has(d.id))linked.set(d.id,null);
   for(const [deviceId,snap]of linked){if(!dids.has(deviceId))throw Error('Order references excluded device');const d=ds.find(d=>d.id===deviceId);
    const current=!!(d.assignment&&String(d.assignment.orderId)===String(o.id)&&d.assignment.orderItemId===i.id);
    rows.DeviceAllocation.push({AllocationId:uuid('allocation:'+i.id+':'+deviceId),OrderLineId:i.id,DeviceId:deviceId,IsCurrent:current,Evidence:snap?(snap.historicalOnly?'historical_backfill':'shipped_snapshot'):'assignment',AllocatedAt:date(current?d.assignment.allocatedAt:null),CostSnapshot:number(snap?.costSnapshot),CostSnapshotSource:snap?.costSnapshotSource?.type??null});
   }
  }
  if(gross-(number(o.couponDiscount)??0)!==number(o.totalPrice))throw Error('Source order total does not match lines/discount: '+o.id);
 }
 const ws=s.warranties.filter(w=>oids.has(String(w.orderId))&&dids.has(w.deviceId));
 for(const w of ws){const a=rows.DeviceAllocation.find(a=>a.DeviceId===w.deviceId&&a.OrderLineId===w.orderItemId);if(!a)throw Error('Missing allocation for warranty');rows.Warranty.push({WarrantyId:String(w.id),AllocationId:a.AllocationId,StartedAt:date(w.startsAt),ExpiresAt:date(w.endsAt),Status:w.status,DateEstimated:!!w.dateEstimated});}
 const wids=new Set(ws.map(w=>String(w.id)));
 for(const c of s.claims.filter(c=>wids.has(String(c.warrantyId)))){
  rows.WarrantyClaim.push({ClaimId:String(c.id),WarrantyId:String(c.warrantyId),Status:c.status,ReportedIssue:null,ReceivedAt:date(c.receivedAt),ReceivedBy:String(c.receivedBy)});
  c.history.forEach((h,i)=>rows.WarrantyClaimHistory.push({HistoryId:h.id||uuid('claim-history:'+c.id+':'+i),ClaimId:String(c.id),StepNumber:i+1,Status:h.status,OccurredAt:date(h.at),ActorId:String(h.actorId),Note:null}));
 }
 return {rows,source:s,sourceIphoneDevices:s.devices.filter(d=>pids.has(String(d.productId))).length,excludedMixedOrders:s.orders.filter(o=>o.items.some(i=>pids.has(String(i.productId)))&&!oids.has(String(o.id))).length};
}
function render(rows){
 let out=`-- GENERATED FROM TechMobile, READ-ONLY snapshot. No website connection needed to execute this file.\nUSE TechMobile_SQLStudy_v2;\nGO\nSET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON; SET ANSI_PADDING ON;\nSET ANSI_WARNINGS ON; SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON; SET NUMERIC_ROUNDABORT OFF;\nGO\nSET XACT_ABORT ON;\nIF @@TRANCOUNT<>0 THROW 51400,N'Chay seed ngoai transaction khac.',1;\nBEGIN TRY\n BEGIN TRAN;\n DECLARE @rc int;\n EXEC @rc=sys.sp_getapplock @Resource=N'TechMobile.SQLStudy.v2.Write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;\n IF @rc<0 THROW 51401,N'Khong lay duoc khoa seed.',1;\n IF ${tables.map(t=>`EXISTS(SELECT 1 FROM dbo.[${t}])`).join(' OR ')}\n THROW 51402,N'Chi nap nguon vao database bai hoc rong; khong ghi de.',1;\n -- Khoi tao lich su goc: tam tat 3 trigger CHI trong transaction nay.\n DISABLE TRIGGER dbo.tr_OrderRules ON dbo.SalesOrder;\n DISABLE TRIGGER dbo.tr_AllocationRules ON dbo.DeviceAllocation;\n DISABLE TRIGGER dbo.tr_WarrantyClaimRules ON dbo.WarrantyClaim;\n`;
 for(const t of tables){const rs=rows[t];if(!rs.length){out+=` -- ${t}: nguon khong co du lieu; giu rong.\n`;continue;}const keys=Object.keys(rs[0]);for(let n=0;n<rs.length;n+=100)out+=` INSERT dbo.[${t}](${keys.map(k=>'['+k+']').join(',')}) VALUES\n`+rs.slice(n,n+100).map(r=>' ('+keys.map(k=>literal(r[k])).join(',')+')').join(',\n')+';\n';}
 out+=` ENABLE TRIGGER dbo.tr_OrderRules ON dbo.SalesOrder;\n ENABLE TRIGGER dbo.tr_AllocationRules ON dbo.DeviceAllocation;\n ENABLE TRIGGER dbo.tr_WarrantyClaimRules ON dbo.WarrantyClaim;\n IF EXISTS(SELECT 1 FROM dbo.Variant v WHERE dbo.fn_AvailableStock(v.ProductId,v.VariantId)<0) THROW 51403,N'Nguon bi am ton.',1;\n IF EXISTS(SELECT 1 FROM dbo.DeviceAllocation a JOIN dbo.Device d ON d.DeviceId=a.DeviceId JOIN dbo.OrderLine l ON l.OrderLineId=a.OrderLineId WHERE d.ProductId<>l.ProductId OR d.VariantId<>l.VariantId) THROW 51404,N'Sai quan he may/dong don.',1;\n COMMIT;\n PRINT 'PASS: source seed imported; all 3 business triggers enabled.';\nEND TRY\nBEGIN CATCH\n IF XACT_STATE()<>0 ROLLBACK;\n THROW;\nEND CATCH;\nGO\n`;
 return formatSql(out,'05_sample_data.sql');
}
async function main(){const result=project(await readSource());const {rows,source:s}=result;
 fs.mkdirSync(path.join(root,'artifacts'),{recursive:true});
 const json=JSON.stringify(rows);const manifest={exportedAt:new Date().toISOString(),sourceDatabase:'TechMobile',sourceRevision:s.revision,scope:'all iPhone catalog; complete iPhone-only orders; devices except current assignments of excluded mixed orders',counts:Object.fromEntries(tables.map(t=>[t,rows[t].length])),sourceIphoneDevices:result.sourceIphoneDevices,excludedCurrentDevices:result.sourceIphoneDevices-rows.Device.length,excludedMixedOrders:result.excludedMixedOrders,missingCompletedAt:rows.SalesOrder.filter(o=>o.Status==='completed'&&!o.CompletedAt).length,sha256:createHash('sha256').update(json).digest('hex'),tableSha256:Object.fromEntries(tables.map(t=>[t,rowHash(rows[t])])),notes:['Supplier/PurchaseReceipt/ReceiptLine intentionally empty: no source records.','User full names, passwords, usernames, contacts and claim free-text are redacted; NULL means redacted where documented.','Source IDs, technical UUIDs, IMEIs and origins preserved.','Allocation/history UUIDs only derived when source relation/event has no ID.','Unknown cost/timestamps remain NULL; historicalOnly stays retired.']};
 fs.writeFileSync(path.join(root,'05_sample_data.sql'),render(rows),'utf8');
 fs.writeFileSync(path.join(root,'SOURCE_MANIFEST.json'),JSON.stringify(manifest,null,2)+'\n','utf8');
 fs.writeFileSync(path.join(root,'artifacts/source-rows.json'),JSON.stringify(rows,null,2)+'\n','utf8');
 console.log(JSON.stringify(manifest,null,2));}
if(require.main===module)main().catch(e=>{console.error(e.message);process.exitCode=1});
module.exports={tables,readSource,project,render};
