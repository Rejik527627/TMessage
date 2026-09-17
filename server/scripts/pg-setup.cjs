// Проверка соединения с локальным PostgreSQL и создание БД tmessage.
// Запуск: node scripts/pg-setup.cjs
const { Client } = require('pg');

const HOST = process.env.PG_HOST || '127.0.0.1';
const PORT = Number(process.env.PG_PORT || 5433);
const USER = process.env.PG_USER || 'postgres';
const PASS = process.env.PG_PASSWORD || 'postgres';
const DB = process.env.PG_DATABASE || 'tmessage';

async function main() {
  const admin = new Client({
    host: HOST, port: PORT, user: USER, password: PASS,
    database: 'postgres', connectionTimeoutMillis: 10000,
  });
  await admin.connect();
  const v = await admin.query('SHOW server_version');
  console.log('PG_OK version=' + v.rows[0].server_version);

  const exists = await admin.query('SELECT 1 FROM pg_database WHERE datname = $1', [DB]);
  if (exists.rowCount === 0) {
    await admin.query(`CREATE DATABASE "${DB}"`);
    console.log('DB_CREATED ' + DB);
  } else {
    console.log('DB_EXISTS ' + DB);
  }
  const dbs = await admin.query('SELECT datname FROM pg_database ORDER BY datname');
  console.log('DBS=' + dbs.rows.map((r) => r.datname).join(','));

  const app = new Client({
    host: HOST, port: PORT, user: USER, password: PASS,
    database: DB, connectionTimeoutMillis: 10000,
  });
  await app.connect();
  const t = await app.query(
    "SELECT count(*)::int AS n FROM information_schema.tables WHERE table_schema='public'",
  );
  console.log('TABLES_IN_' + DB + '=' + t.rows[0].n);
  await app.end();
  await admin.end();
}

main().catch((e) => {
  console.error('PG_FAIL ' + e.message);
  process.exit(1);
});
