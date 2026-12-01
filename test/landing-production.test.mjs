import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';

test('landing page does not publish demo credentials', async () => {
  const config = await fs.readFile(
    new URL('../src/data/config.js', import.meta.url),
    'utf8',
  );
  const download = await fs.readFile(
    new URL('../src/components/DownloadSection.jsx', import.meta.url),
    'utf8',
  );
  const install = await fs.readFile(
    new URL('../src/components/InstallModal.jsx', import.meta.url),
    'utf8',
  );
  const roles = await fs.readFile(
    new URL('../src/components/UserRolesSection.jsx', import.meta.url),
    'utf8',
  );

  assert.doesNotMatch(config, /demoAccounts|password123|maria@email\.com|ana\.bhw@email\.com/i);
  assert.doesNotMatch(download, /demo|password123|copyDemo|demoAccounts/i);
  assert.doesNotMatch(install, /demo|password123|demoAccounts/i);
  assert.doesNotMatch(roles, /demo|password123|demoAccounts|copyDemo/i);
});
