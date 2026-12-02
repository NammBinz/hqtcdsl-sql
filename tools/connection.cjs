// Kết nối độc lập cho các công cụ tùy chọn; chạy file SQL trong SSMS không cần Node.
const sql = require('mssql/msnodesqlv8');
function config(database = 'TechMobile_SQLStudy_v2') {
    if (!/^[A-Za-z][A-Za-z0-9_]{0,100}$/.test(database)) {
        throw Error('Tên database SQL Server không hợp lệ');
    }
    const server = process.env.SQLSERVER_SERVER || '.';
    const driver = process.env.SQLSERVER_ODBC_DRIVER || 'ODBC Driver 17 for SQL Server';
    const quote = value => '{' + String(value).replace(/}/g, '}}') + '}';
    return {
        connectionString: `Driver=${quote(driver)};Server=${quote(server)};Database=${quote(database)};Trusted_Connection=Yes;`,
        connectionTimeout: 15000,
        requestTimeout: 60000,
        pool: { max: 8, min: 0, idleTimeoutMillis: 30000 },
        options: { useUTC: true, abortTransactionOnError: true }
    };
}
async function connect(database) {
    const pool = new sql.ConnectionPool(config(database));
    pool.on('error', () => {});
    await pool.connect();
    return pool;
}
async function sourceRevision(pool) {
    const exists = (await pool.request().query("SELECT DB_ID(N'TechMobile') AS SourceId")).recordset[0].SourceId;
    if (exists == null) return null;
    const meta = (await pool.request().query("SELECT OBJECT_ID(N'TechMobile.tm.StoreMeta', N'U') AS MetaId")).recordset[0].MetaId;
    if (meta == null) return null;
    return (await pool.request().query('SELECT CONVERT(varchar(30),Revision) AS Revision FROM TechMobile.tm.StoreMeta WHERE Id=1')).recordset[0]?.Revision ?? null;
}
module.exports = { sql, config, connect, sourceRevision };
