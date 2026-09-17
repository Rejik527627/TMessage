try {
  const asar = require('@electron/asar');
  const p = 'dist_exe/win-unpacked/resources/app.asar';
  const m = asar.extractFile(p, 'main.js').toString().split('\n');
  console.log('line79:', m[78]);
  const all = m.join('\n');
  console.log('has TS generic Promise<boolean>:', all.includes('Promise<boolean>'));
  console.log('has TM_DESKTOP:', all.includes('TM_DESKTOP'));
  console.log('has TCP waitForPg:', all.includes("require('net').connect"));
} catch (e) {
  console.error('ERR:', e.message);
}