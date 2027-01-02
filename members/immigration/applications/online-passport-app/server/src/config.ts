/**
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (c) 2027 Lanka Software Foundation
 */

import 'dotenv/config';

/** Reads a setting that the server can't run without. */
function required(name: string): string {
  const value = process.env[name];
  if (!value) {
    throw new Error(`${name} is not set`);
  }
  return value;
}

/** FUDI, where citizens sign in, and this app's client there. */
export const fudi = {
  url: required('FUDI_URL'),
  /** FUDI's signing keys, at an address this server can reach. */
  jwksUrl: required('FUDI_JWKS_URL'),
  clientId: required('FUDI_CLIENT_ID'),
};
