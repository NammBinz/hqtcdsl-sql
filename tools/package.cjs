const fs=require('node:fs');
const path=require('node:path');
const {createHash}=require('node:crypto');
const root=path.resolve(__dirname,'..');
const files=['01_schema.sql','02_functions.sql','03_triggers.sql','04_procedures.sql','05_sample_data.sql','07_queries.sql'];
const header=[
 '-- ============================================================',
 '-- BÀI SQL SERVER V2: TOÀN BỘ MÃ SQL VÀ DỮ LIỆU MẪU',
 '--',
 '-- Gồm DDL, DML, hàm, thủ tục, trigger, chỉ mục và truy vấn.',
 '-- Chạy F5 trong SSMS: chọn file này hoặc các file 01 đến 05.',
 '-- Không cần chế độ SQLCMD hay kết nối database project.',
 '-- Không tự chạy kiểm thử hoặc giao dịch thực hành.',
 '-- ============================================================'
].join('\n');
const out=header+'\n\n\n'+files.map(file=>[
 '-- ============================================================',
 '-- PHẦN: '+file,
 '-- ============================================================',
 '',
 fs.readFileSync(path.join(root,file),'utf8').replace(/^\uFEFF/,'').trimEnd(),
 ''
].join('\n')).join('\n\n');
fs.writeFileSync(path.join(root,'00_all.sql'),out.trimEnd()+'\n','utf8');
console.log(JSON.stringify({file:'00_all.sql',bytes:Buffer.byteLength(out+'\n'),sha256:createHash('sha256').update(out+'\n').digest('hex')}));
