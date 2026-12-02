// Never writes TechMobile or an existing lesson DB. Every test owns a new marked database.
const fs=require('node:fs');const path=require('node:path');const assert=require('node:assert/strict');const {randomUUID}=require('node:crypto');const {spawnSync}=require('node:child_process');
const {connect,sql,sourceRevision}=require('./connection.cjs');const {rowHash}=require('./common.cjs');
const root=path.resolve(__dirname,'..');
const files=['01_schema.sql','02_functions.sql','03_triggers.sql','04_procedures.sql','05_sample_data.sql'];
function batches(text){return text.replace(/^\uFEFF/,'').split(/^\s*GO\s*(?:--[^\r\n]*)?\r?$/im).filter(s=>s.trim());}
async function executeFile(pool,file,database){let code=fs.readFileSync(path.join(root,file),'utf8');if(file==='01_schema.sql'||file==='00_all.sql')code=code.substring(code.search(/USE TechMobile_SQLStudy_v2;\s*GO/i)).replace(/^USE TechMobile_SQLStudy_v2;\s*GO/i,'');code=code.replaceAll('USE TechMobile_SQLStudy_v2;',`USE [${database}];`);if(!code)throw Error('Schema boundary missing');if(process.argv.includes('--sqlcmd')&&file!=='06_tests.sql'){const temp=path.join(root,'artifacts',database+'-'+file);fs.mkdirSync(path.dirname(temp),{recursive:true});fs.writeFileSync(temp,code);const result=spawnSync('sqlcmd',['-S',process.env.SQLSERVER_SERVER||'.','-d',database,'-E','-C','-I','-b','-f','65001','-i',temp],{windowsHide:true,encoding:'utf8',timeout:60000});if(result.error||result.status!==0){const output=(result.stderr||'')+(result.stdout||'');const e=Error(file+' via sqlcmd failed: '+(output||result.error?.message||'SQL error'));e.number=Number(output.match(/Msg (\d+)/)?.[1]||0);throw e;}return;}for(const b of batches(code)){let r;try{r=await pool.request().query(b);}catch(e){e.message=file+": "+e.message;throw e;}for(const set of r.recordsets||[])if(set[0]?.TestResult)console.log(set[0].TestResult);}}
async function main(){
 const fixture='TechMobile_SQLStudy_Test_'+randomUUID().replaceAll('-','');const marker=randomUUID();const master=await connect('master');let pool,created=false;const checks=[];let sourceBefore,sourceAfter;
 try{
  sourceBefore=await sourceRevision(master);
  await master.request().query(`CREATE DATABASE [${fixture}]`);created=true;pool=await connect(fixture);
  await pool.request().input('marker',sql.NVarChar(100),marker).query("EXEC sys.sp_addextendedproperty @name=N'SQLStudyFixture',@value=@marker");
  for(const file of (process.argv.includes('--bundle')?['00_all.sql']:files))await executeFile(pool,file,fixture);
  const manifest=JSON.parse(fs.readFileSync(path.join(root,'SOURCE_MANIFEST.json'),'utf8'));
  for(const [t,count]of Object.entries(manifest.counts)){assert.match(t,/^[A-Za-z]+$/);const rs=(await pool.request().query(`SELECT * FROM dbo.[${t}]`)).recordset;assert.equal(rs.length,count,t+' row count');assert.equal(rowHash(rs),manifest.tableSha256[t],t+' exact source projection');}
  checks.push('Exact source projection: all 15 tables match source row hashes, IDs, IMEIs, dates and costs');console.log('PASS: 15 source table hashes');
  const objects=(await pool.request().query("SELECT (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0)t,(SELECT COUNT(*) FROM sys.procedures WHERE is_ms_shipped=0)p,(SELECT COUNT(*) FROM sys.objects WHERE type IN('FN','IF','TF') AND is_ms_shipped=0)f,(SELECT COUNT(*) FROM sys.triggers WHERE is_ms_shipped=0)tr,(SELECT COUNT(*) FROM sys.triggers WHERE is_disabled=1)disabled")).recordset[0];assert.deepEqual(objects,{t:15,p:8,f:3,tr:3,disabled:0});checks.push('15 tables / 8 procedures / 3 functions / 3 enabled triggers');
  await executeFile(pool,'07_queries.sql',fixture);await executeFile(pool,'08_demo.sql',fixture);await executeFile(pool,'06_tests.sql',fixture);checks.push('13 T-SQL business scenarios; read queries; default demo makes no writes');
  await concurrency(pool,fixture);checks.push('Two independent SQL pools: last unit and duplicate IMEI committed at most once');
  // Seed must fail on populated lesson; table hashes/counts must remain unchanged.
  const before=(await pool.request().query('SELECT COUNT(*) n FROM dbo.SalesOrder')).recordset[0].n;let rejected=false;
  try{await executeFile(pool,'05_sample_data.sql',fixture);}catch(e){rejected=e.number===51402;}
  assert.equal(rejected,true,'seed rerun guard');assert.equal((await pool.request().query('SELECT COUNT(*) n FROM dbo.SalesOrder')).recordset[0].n,before);checks.push('Seed rerun rejected without changes');
  sourceAfter=await sourceRevision(master);assert.equal(sourceAfter,sourceBefore,'source revision unchanged');checks.push(sourceBefore==null?'Independent lesson test: project source database absent or has no metadata':'Project source revision unchanged');
  const report={testedAt:new Date().toISOString(),passed:true,mode:(process.argv.includes('--bundle')?'bundle':'split-files')+(process.argv.includes('--sqlcmd')?'+sqlcmd':''),fixture,sourceRevisionBefore:sourceBefore,sourceRevisionAfter:sourceAfter,objects,checks};
  fs.mkdirSync(path.join(root,'artifacts'),{recursive:true});fs.writeFileSync(path.join(root,'artifacts/test-result.json'),JSON.stringify(report,null,2)+'\n');console.log(JSON.stringify(report,null,2));
 }finally{
  if(pool)await pool.close();
  if(created){const verify=await connect(fixture);let matched=false;try{const result=await verify.request().query("SELECT CONVERT(nvarchar(100),value) marker FROM sys.extended_properties WHERE class=0 AND name=N'SQLStudyFixture'");matched=result.recordset[0]?.marker===marker;}finally{await verify.close();}
   if(!matched||!/^TechMobile_SQLStudy_Test_[0-9a-f]{32}$/.test(fixture))throw Error('Refusing cleanup: fixture marker/name mismatch');
   await master.request().query(`ALTER DATABASE [${fixture}] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [${fixture}];`);console.log('Removed owned marked test database.');
  }await master.close();
 }
}
async function concurrency(pool,database){
 const other=await connect(database);
 try{
  const r=(await pool.request().query("SELECT TOP(1) v.ProductId,v.VariantId FROM dbo.Variant v JOIN dbo.Product p ON p.ProductId=v.ProductId WHERE v.IsActive=1 AND p.IsActive=1 AND dbo.fn_AvailableStock(v.ProductId,v.VariantId)>0 ORDER BY v.ProductId,v.VariantId")).recordset[0];assert.ok(r);
  const customer=(await pool.request().query("SELECT TOP(1) UserId FROM dbo.[User] WHERE Role='customer' AND IsActive=1")).recordset[0].UserId;
  // Reserve every remaining available unit with one order; a concurrent second order must lose.
  const batch=`BEGIN TRY DECLARE @rows dbo.OrderInput,@id char(13); INSERT @rows SELECT @p,@v,CONVERT(int,dbo.fn_AvailableStock(@p,@v)); EXEC dbo.usp_PlaceOrder @CustomerId=@u,@Rows=@rows,@OrderId=@id OUTPUT; SELECT @id OrderId,0 ErrorNumber; END TRY BEGIN CATCH SELECT CAST(NULL AS char(13)) OrderId,ERROR_NUMBER() ErrorNumber; END CATCH;`;
  // Fixed quantities avoid recomputing stock inside the losing request before taking the applock.
  const qty=(await pool.request().input('p',sql.Char(13),r.ProductId).input('v',sql.Char(13),r.VariantId).query('SELECT CONVERT(int,dbo.fn_AvailableStock(@p,@v)) n')).recordset[0].n;
  if(qty>1)await pool.request().input('p',sql.Char(13),r.ProductId).input('v',sql.Char(13),r.VariantId).input('u',sql.Char(13),customer).query(batch.replace('CONVERT(int,dbo.fn_AvailableStock(@p,@v))',String(qty-1)));
  const fixed=batch.replace('CONVERT(int,dbo.fn_AvailableStock(@p,@v))','1');
  const requestFixed=p=>p.request().input('p',sql.Char(13),r.ProductId).input('v',sql.Char(13),r.VariantId).input('u',sql.Char(13),customer).query(fixed);
  const result=await Promise.all([requestFixed(pool),requestFixed(other)]);assert.deepEqual(result.map(r=>r.recordset[0].ErrorNumber).sort((a,b)=>a-b),[0,51213]);
  const stock=(await pool.request().input('p',sql.Char(13),r.ProductId).input('v',sql.Char(13),r.VariantId).query('SELECT dbo.fn_AvailableStock(@p,@v) n')).recordset[0].n;assert.equal(Number(stock),0);
  const actor=(await pool.request().query("SELECT TOP(1) UserId FROM dbo.[User] WHERE Role='admin' AND IsActive=1")).recordset[0].UserId;
  const d=(await pool.request().query("SELECT TOP(1) d.DeviceId,d.IMEI,d.ProductId,d.VariantId,d.PurchaseCost FROM dbo.Device d JOIN dbo.Variant v ON v.ProductId=d.ProductId AND v.VariantId=d.VariantId JOIN dbo.Product p ON p.ProductId=v.ProductId WHERE d.Status='available' AND v.IsActive=1 AND p.IsActive=1 AND dbo.fn_AvailableStock(v.ProductId,v.VariantId)>0 AND NOT EXISTS(SELECT 1 FROM dbo.DeviceAllocation a WHERE a.DeviceId=d.DeviceId) ORDER BY d.DeviceId")).recordset[0];assert.ok(d);
  await pool.request().input('d',sql.UniqueIdentifier,d.DeviceId).query('DELETE dbo.Device WHERE DeviceId=@d');
  const receive=p=>p.request().input('u',sql.Char(13),actor).input('imei',sql.VarChar(15),d.IMEI).input('p',sql.Char(13),d.ProductId).input('v',sql.Char(13),d.VariantId).input('cost',sql.Decimal(18,0),d.PurchaseCost).query("BEGIN TRY DECLARE @rows dbo.StockInput,@id char(13);INSERT @rows(IMEI,ProductId,VariantId,UnitCost) VALUES(@imei,@p,@v,@cost);EXEC dbo.usp_ReceiveStock @ActorId=@u,@Rows=@rows,@ReceiptId=@id OUTPUT;SELECT @id ReceiptId,0 ErrorNumber; END TRY BEGIN CATCH SELECT CAST(NULL AS char(13)) ReceiptId,ERROR_NUMBER() ErrorNumber; END CATCH;");
  const rr=await Promise.all([receive(pool),receive(other)]);assert.deepEqual(rr.map(r=>r.recordset[0].ErrorNumber).sort((a,b)=>a-b),[0,51205]);console.log('PASS: concurrent stock reservation and duplicate IMEI');
 }finally{await other.close();}
}
if(require.main===module)main().catch(e=>{console.error(e.stack);process.exitCode=1});
module.exports={executeFile,batches};
