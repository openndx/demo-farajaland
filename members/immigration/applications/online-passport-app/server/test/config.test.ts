/**
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (c) 2027 Lanka Software Foundation
 */

import assert from 'node:assert/strict';
import { test } from 'node:test';

test('the server does not start without a setting it needs', async () => {
  process.env.FUDI_URL = 'http://fudi.test';
  process.env.FUDI_JWKS_URL = 'http://fudi.test/jwks';
  process.env.FUDI_CLIENT_ID = '';
  await assert.rejects(import('../src/index'), /FUDI_CLIENT_ID is not set/);
});
