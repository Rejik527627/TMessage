/**
 * Создание БД и применение схемы для десктоп-режима.
 * psql/pg_isready в embedded-postgres отсутствуют — всё через Prisma.
 */
import { PrismaClient } from '@prisma/client';
import fs from 'fs';
import path from 'path';

/** Применяет schema.sql (statement за statement'ом) и создаёт БД при первом запуске. */
export async function ensureDesktopSchema(): Promise<void> {
  const url = process.env.DATABASE_URL!;
  const dbName = (url.match(/\/([^/?]+)(\?|$)/) || [])[1] || 'tmessage';
  const adminUrl = url.replace(/\/[^/?]+(\?|$)/, '/postgres$1');

  // 1) CREATE DATABASE (idempotent: ловим duplicate)
  const admin = new PrismaClient({ datasourceUrl: adminUrl });
  try {
    await admin.$executeRawUnsafe(`CREATE DATABASE "${dbName}"`);
    console.log(`  [bootstrap] база "${dbName}" создана`);
  } catch (e: unknown) {
    const msg = String(e instanceof Error ? e.message : e);
    if (!/already exists|duplicate/i.test(msg)) {
      console.error('  [bootstrap] CREATE DATABASE:', msg.slice(0, 200));
    }
  } finally {
    await admin.$disconnect();
  }

  // 2) Схема — только если таблиц ещё нет
  const client = new PrismaClient({ datasourceUrl: url });
  try {
    const has = await client.$queryRawUnsafe<Array<{ ok: boolean }>>(
      `SELECT to_regclass('"User"') IS NOT NULL AS ok`,
    );
    if (has?.[0]?.ok) return;

    const schemaPath = process.env.TM_SCHEMA_SQL || path.join(__dirname, '../schema.sql');
    if (!fs.existsSync(schemaPath)) {
      console.error('  [bootstrap] schema.sql не найден:', schemaPath);
      return;
    }
    const sql = fs.readFileSync(schemaPath, 'utf8');
    const statements = sql
      .split(';')
      .map(s => s.replace(/--.*$/gm, '').trim())
      .filter(Boolean);
    for (const st of statements) {
      await client.$executeRawUnsafe(st);
    }
    console.log(`  [bootstrap] схема применена (${statements.length} statements)`);
  } catch (e: unknown) {
    console.error('  [bootstrap] применение схемы:', String(e instanceof Error ? e.message : e).slice(0, 300));
  } finally {
    await client.$disconnect();
  }
}