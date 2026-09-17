/**
 * Создаёт базу `tmessage` в локальном PostgreSQL, если её ещё нет.
 *
 * Запуск: node scripts/create-db.cjs
 */
const { Client } = require('pg');

const HOST = process.env.PGHOST || '127.0.0.1';
const PORT = Number(process.env.PG_PORT || 5433);
const USER = process.env.PG_USER || 'postgres';
const PASSWORD = process.env.PG_PASSWORD || 'postgres';
const DB = process.env.PG_DATABASE || 'tmessage';

(async () => {
  const client = new Client({ host: HOST, port: PORT, user: USER, password: PASSWORD, database: 'postgres' });
  try {
    await client.connect();
    const { rows } = await client.query('SELECT datname FROM pg_database');
    if (rows.some((r) => r.datname === DB)) {
      console.log(`[pg] база "${DB}" уже существует`);
    } else {
      await client.query(`CREATE DATABASE "${DB}"`);
      console.log(`[pg] база "${DB}" создана`);
    }
  } catch (e) {
    console.error('[pg] ошибка:', e.message);
    process.exitCode = 1;
  } finally {
    await client.end().catch(() => {});
  }
})();
