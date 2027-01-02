/**
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (c) 2027 Lanka Software Foundation
 */

import assert from 'node:assert/strict';
import { Server } from 'node:http';
import { AddressInfo } from 'node:net';
import { after, before, beforeEach, test } from 'node:test';
import express from 'express';
import { CryptoKey, exportJWK, generateKeyPair, JWTPayload, SignJWT } from 'jose';

const FUDI = 'http://fudi.test';
const CLIENT = 'PASSPORT_APP';
const NIC = 'FL-4829105736';
const OTHER_NIC = 'FL-6081734925';
const QUERY = 'query GetPersonInfo($nic: String!) { personInfo(nic: $nic) { fullName } }';
const ANSWER = { data: { personInfo: { fullName: 'Suresh Fernando' } } };

let fudiKey: CryptoKey;
let outside: Server; // plays FUDI's key endpoint and the exchange
let app: Server;
let forwarded: { authorization?: string; query: string; variables: unknown }[];
let exchangeAnswer: { status: number; body: unknown };

const listen = (handler: express.Application) =>
  new Promise<Server>((resolve) => {
    const server = handler.listen(0, '127.0.0.1', () => resolve(server));
  });
const address = (server: Server) => `http://127.0.0.1:${(server.address() as AddressInfo).port}`;

before(async () => {
  const keys = await generateKeyPair('RS256');
  fudiKey = keys.privateKey;
  const publicKey = { ...(await exportJWK(keys.publicKey)), kid: 'fudi', alg: 'RS256' };

  const stub = express().use(express.json());
  stub.get('/jwks', (req, res) => void res.json({ keys: [publicKey] }));
  stub.post('/token', (req, res) => void res.json({ access_token: 'the-apps-own-token', expires_in: 3600 }));
  stub.post('/graphql', (req, res) => {
    forwarded.push({ authorization: req.headers.authorization, ...req.body });
    res.status(exchangeAnswer.status).json(exchangeAnswer.body);
  });
  outside = await listen(stub);

  // The app reads its settings when it is imported.
  process.env.FUDI_URL = FUDI;
  process.env.FUDI_JWKS_URL = `${address(outside)}/jwks`;
  process.env.FUDI_CLIENT_ID = CLIENT;
  process.env.TOKEN_URL = `${address(outside)}/token`;
  process.env.NDX_GRAPHQL_API_URL = `${address(outside)}/graphql`;
  app = await listen((await import('../src/index')).default);
});

after(() => {
  for (const server of [app, outside]) {
    server?.close();
    server?.closeAllConnections();
  }
});

beforeEach(() => {
  forwarded = [];
  exchangeAnswer = { status: 200, body: ANSWER };
});

/** An access token as FUDI issues it, apart from the given differences. */
function token(claims: JWTPayload = {}, { key = fudiKey, typ = 'at+jwt' } = {}): Promise<string> {
  const year2100 = 4102444800;
  return new SignJWT({ iss: FUDI, aud: CLIENT, sub: 'citizen', nic: NIC, exp: year2100, ...claims })
    .setProtectedHeader({ alg: 'RS256', kid: 'fudi', typ })
    .sign(key);
}

async function ask(bearer: string | null, body: unknown = { query: QUERY, variables: { nic: NIC } }) {
  const response = await fetch(`${address(app)}/api/graphql`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...(bearer && { Authorization: `Bearer ${bearer}` }) },
    body: JSON.stringify(body),
  });
  const answer: any = await response.json();
  return { status: response.status, answer, code: answer.errors?.[0].extensions.code };
}

test("forwards a citizen's query for their own NIC, with the app's own token", async () => {
  const { status, answer } = await ask(await token());

  assert.equal(status, 200);
  assert.deepEqual(answer, ANSWER);
  assert.equal(forwarded.length, 1);
  assert.equal(forwarded[0].authorization, 'Bearer the-apps-own-token');
  assert.deepEqual(forwarded[0].variables, { nic: NIC });
  assert.match(forwarded[0].query, /personInfo\(nic: \$nic\)/);
});

test('refuses a request without a token that FUDI issued to this app', async () => {
  const stranger = (await generateKeyPair('RS256')).privateKey;
  const tokens: Record<string, string | null> = {
    'no token': null,
    'not a token': 'abc',
    'signed by another key': await token({}, { key: stranger }),
    expired: await token({ exp: 1 }),
    'without an expiry': await token({ exp: undefined }),
    "another client's": await token({ aud: 'NDX' }),
    "another issuer's": await token({ iss: 'http://localhost:8090' }),
    'an ID token': await token({}, { typ: 'JWT' }),
    'without a NIC': await token({ nic: undefined }),
  };
  for (const [name, bearer] of Object.entries(tokens)) {
    const { status, code } = await ask(bearer);
    assert.deepEqual([status, code], [401, 'UNAUTHENTICATED'], name);
  }
  assert.equal(forwarded.length, 0);
});

test("refuses a query for anything but the citizen's own NIC", async () => {
  const bodies: Record<string, unknown> = {
    'another NIC': { query: QUERY, variables: { nic: OTHER_NIC } },
    'a default for a missing variable': {
      query: `query ($nic: String! = "${OTHER_NIC}") { personInfo(nic: $nic) { fullName } }`,
    },
    'another NIC in the query': {
      query: `{ personInfo(nic: "${OTHER_NIC}") { fullName } }`,
      variables: { nic: NIC },
    },
    'another NIC in a second field': {
      query: `query ($nic: String!) { personInfo(nic: $nic) { name } b: personInfo(nic: "${OTHER_NIC}") { name } }`,
      variables: { nic: NIC },
    },
    'another NIC in a fragment': {
      query: `query ($nic: String!) { ...f } fragment f on Query { personInfo(nic: "${OTHER_NIC}") { name } }`,
      variables: { nic: NIC },
    },
    'another NIC in another variable': {
      query: 'query ($other: String!) { personInfo(nic: $other) { fullName } }',
      variables: { nic: NIC, other: OTHER_NIC },
    },
  };
  for (const [name, body] of Object.entries(bodies)) {
    const { status, code } = await ask(await token(), body);
    assert.deepEqual([status, code], [403, 'FORBIDDEN'], name);
  }
  assert.equal(forwarded.length, 0);
});

test('refuses a request without a valid query', async () => {
  for (const body of [{}, { query: 5 }, { query: '' }, { query: 'query {' }, []]) {
    const { status, code } = await ask(await token(), body);
    assert.deepEqual([status, code], [400, 'BAD_REQUEST'], JSON.stringify(body));
  }
  assert.equal(forwarded.length, 0);
});

test("returns the exchange's errors", async () => {
  const consentNeeded = { data: null, errors: [{ message: 'Consent needed', extensions: { code: 'CE_NOT_APPROVED' } }] };
  exchangeAnswer = { status: 200, body: consentNeeded };
  assert.deepEqual((await ask(await token())).answer, consentNeeded);

  exchangeAnswer = { status: 429, body: {} };
  assert.equal((await ask(await token())).status, 429);

  // The exchange refuses the app, not the citizen.
  exchangeAnswer = { status: 401, body: {} };
  const { status, code } = await ask(await token());
  assert.deepEqual([status, code], [502, 'INTERNAL_SERVER_ERROR']);
});

test('tells the browser where to sign in', async () => {
  const response = await fetch(`${address(app)}/api/config`);
  assert.deepEqual(await response.json(), { fudiUrl: FUDI, fudiClientId: CLIENT });
});
