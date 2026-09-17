import EmbeddedPostgres from 'embedded-postgres';
import path from 'node:path';
import fs from 'node:fs';

/**
 * Локальный PostgreSQL для TMessage.
 *
 * Поднимает встроенный кластер (binaries из npm-пакета embedded-postgres),
 * данные — в `server/pgdata`. Админ-права не нужны, служба Windows не требуется.
 * Порт 5433, чтобы не конфликтовать с системной установкой (5432).
 */

export const PG_PORT = Number(process.env.PG_PORT ?? 5433);
export const PG_USER = process.env.PG_USER ?? 'postgres';
export const PG_PASSWORD = process.env.PG_PASSWORD ?? 'postgres';
export const PG_DATABASE = process.env.PG_DATABASE ?? 'tmessage';

const DATA_DIR = resolveDataDir();

/**
 * PostgreSQL (`initdb`) не умеет работать с non-ASCII путями в Windows:
 * при кириллице в каталоге падает «invalid byte sequence for encoding UTF8».
 * Поэтому если путь содержит не-ASCII символы, кладём данные в `C:/tm_pgdata`.
 */
function resolveDataDir(): string {
  const configured = process.env.PG_DATA_DIR;
  if (configured && configured.trim()) {
    return path.resolve(configured);
  }
  const local = path.resolve(process.cwd(), 'pgdata');
  return /^[\x20-\x7E]+$/.test(local) ? local : path.resolve('C:/tm_pgdata');
}

let instance: EmbeddedPostgres | null = null;

/** Запускает кластер (initdb при первом запуске) и создаёт БД tmessage. */
export async function startPostgres(): Promise<EmbeddedPostgres> {
  if (instance) return instance;

  const isInitialised = fs.existsSync(path.join(DATA_DIR, 'PG_VERSION'));

  const pg = new EmbeddedPostgres({
    databaseDir: DATA_DIR,
    port: PG_PORT,
    user: PG_USER,
    password: PG_PASSWORD,
    persistent: true,
    initdbFlags: ['--encoding=UTF8', '--locale=C'],
    onLog: (m) => {
      if (process.env.PG_VERBOSE === '1') console.log(`[pg] ${m}`);
    },
    onError: (e) => console.error('[pg]', e instanceof Error ? e.message : e),
  });

  if (!isInitialised) {
    console.log('[pg] initdb → %s', DATA_DIR);
    await pg.initialise();
  }

  console.log('[pg] start on 127.0.0.1:%d', PG_PORT);
  await pg.start();

  try {
    await pg.createDatabase(PG_DATABASE);
    console.log('[pg] database "%s" created', PG_DATABASE);
  } catch (err) {
    const msg = err instanceof Error ? err.message : String(err);
    if (/already exists/i.test(msg)) {
      console.log('[pg] database "%s" already exists', PG_DATABASE);
    } else {
      throw err;
    }
  }

  instance = pg;
  return pg;
}

/** Останавливает кластер (данные сохраняются: persistent = true). */
export async function stopPostgres(): Promise<void> {
  if (!instance) return;
  await instance.stop();
  instance = null;
}

export function pgUrl(): string {
  return `postgresql://${PG_USER}:${PG_PASSWORD}@127.0.0.1:${PG_PORT}/${PG_DATABASE}?schema=public`;
}
