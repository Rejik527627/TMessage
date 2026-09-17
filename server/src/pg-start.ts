/**
 * Отдельный процесс: только PostgreSQL, без API-сервера.
 * Использование: npm run pg
 */
import 'dotenv/config';
import { startPostgres, stopPostgres, pgUrl } from './pg.js';

async function main() {
  await startPostgres();
  console.log('[pg] ready: %s', pgUrl());

  const shutdown = async () => {
    console.log('[pg] stopping…');
    await stopPostgres();
    process.exit(0);
  };

  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

main().catch((err) => {
  console.error('[pg] failed:', err);
  process.exit(1);
});
