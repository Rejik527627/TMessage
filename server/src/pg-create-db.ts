/**
 * Создаёт базу `tmessage` в локальном PostgreSQL, если её ещё нет.
 *
 * Prisma `db push` не умеет создавать саму БД, а psql в portable-сборке нет,
 * поэтому подключаемся к служебной базе `postgres` через драйвер `pg`.
 *
 * Запуск: npx tsx src/pg-create-db.ts
 */
import { Client } from 'pg';

const PORT = Number(process.env.PG_PORT ?? 5433);
const USER = process.env.PG_USER ?? 'postgres';
const PASSWORD = process.env.PG_PASSWORD ?? 'postgres';
const DB = process.env.PG_DATABASE ?? 'tmessage';

async function main(): Promise<void> {
  const client = new Client({
    host: '127.0.0.1',
    port: PORT,
    user: USER,
    password: PASSWORD,
    database: 'postgres',
  });

  await client.connect();
  const { rows } = await client.query<{ datname: string }>(
    'SELECT datname FROM pg_database',
  );
  const exists = rows.some((r) => r.datname === DB);

  if (exists) {
    console.log(`[pg] база "${DB}" уже существует`);
  } else {
    await client.query(`CREATE DATABASE "${DB}"`);
    console.log(`[pg] база "${DB}" создана`);
  }

  await client.end();
}

main().catch((err) => {
  console.error('[pg] ошибка создания базы:', err instanceof Error ? err.message : err);
  process.exit(1);
});
