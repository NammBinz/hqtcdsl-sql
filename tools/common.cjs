const {createHash}=require('node:crypto');
function rowHash(rows){return createHash('sha256').update(rows.map(row=>JSON.stringify(Object.fromEntries(Object.keys(row).sort().map(k=>{let v=row[k];if(v instanceof Date)v=v.toISOString().replace('Z','');if(typeof v==='boolean')v=v?1:0;if(typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v))v=v.toLowerCase();return[k,v];})))).sort().join('\n')).digest('hex');}
module.exports={rowHash};
