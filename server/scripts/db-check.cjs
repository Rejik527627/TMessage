// Проверка состояния локальной PostgreSQL (порт 5433) для TMessage.
const { Client } = require('pg');

const cfg = {
  host: process.env.PG_HOST || '127.0.0.1',
  port: Number(process.env.PG_PORT || 5433),
  user: process.env.PG_USER || 'postgres',
  password: process.env.PG_PASSWORD || 'postgres',
  database: process.env.PG_DATABASE || 'tmessage',
};

(async () => {
  const c = new Client(cfg);
  try {
    await c.connect();
    const t = await c.query(
      "select table_name from information_schema.tables where table_schema='public' order by table_name"
    );
    console.log('TABLES', t.rows.map((r) => r.table_name).join(', '));
    const u = await c.query('select count(*)::int as n from "User"');
    console.log('USERS', u.rows[0].n);
  } catch (e) {
    console.log('ERR', e.message);
  } finally {
    await c.end().catch(() => {});
  }
})();
