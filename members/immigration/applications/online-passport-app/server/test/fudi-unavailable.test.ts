/**
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (c) 2027 Lanka Software Foundation
 */

import assert from 'node:assert/strict';
import { createServer, Server } from 'node:http';
import { AddressInfo } from 'node:net';
import { test } from 'node:test';
import { generateKeyPair, SignJWT } from 'jose';

const start = async (server: Server) => {
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  return `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
};
const stop = (server: Server) => {
  server.close();
  server.closeAllConnections();
};

// In a file of its own: the app keeps FUDI's keys once it has them.
test("answers 503 when FUDI's keys can't be fetched", async () => {
  let status = 500;
  const fudi = createServer((req, res) => void res.writeHead(status).end('{}'));
  process.env.FUDI_URL = 'http://fudi.test';
  process.env.FUDI_JWKS_URL = await start(fudi);
  process.env.FUDI_CLIENT_ID = 'PASSPORT_APP';
  const server = createServer((await import('../src/index')).default);
  const app = await start(server);
  const { privateKey } = await generateKeyPair('RS256');
  const token = await new SignJWT({ nic: 'FL-4829105736' }).setProtectedHeader({ alg: 'RS256' }).sign(privateKey);
  const ask = async () =>
    (await fetch(`${app}/api/graphql`, { method: 'POST', headers: { Authorization: `Bearer ${token}` } })).status;

  try {
    assert.equal(await ask(), 503, 'an HTTP error');
    status = 200;
    assert.equal(await ask(), 503, 'an answer without keys');
    stop(fudi);
    assert.equal(await ask(), 503, 'no connection');
  } finally {
    stop(fudi);
    stop(server);
  }
});
