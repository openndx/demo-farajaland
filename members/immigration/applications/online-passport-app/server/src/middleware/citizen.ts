/**
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (c) 2027 Lanka Software Foundation
 */

import { NextFunction, Request, Response } from 'express';
import { createRemoteJWKSet, errors, jwtVerify } from 'jose';
import { fudi } from '../config';
import { sendError } from '../errors';

const fudiKeys = createRemoteJWKSet(new URL(fudi.jwksUrl));

/** jose's errors when it gets no keys from FUDI, which say nothing about the token. */
const noKeys: string[] = [errors.JOSEError.code, errors.JWKSTimeout.code, errors.JWKSInvalid.code];

/**
 * Accepts only a request with an access token that FUDI issued for this app, and
 * puts the citizen's NIC from the token in res.locals.nic.
 */
export async function requireCitizen(req: Request, res: Response, next: NextFunction): Promise<void> {
  const token = req.headers.authorization?.replace(/^Bearer /i, '') ?? '';
  try {
    const { payload } = await jwtVerify(token, fudiKeys, {
      issuer: fudi.url,
      audience: fudi.clientId,
      // An ID token has the same issuer and audience, but isn't meant for a server.
      typ: 'at+jwt',
      requiredClaims: ['exp', 'nic'],
    });
    res.locals.nic = payload.nic;
  } catch (error: any) {
    console.error('Citizen token not accepted:', error.code ?? error.message);
    // A failed connection isn't a JOSEError
    if (!(error instanceof errors.JOSEError) || noKeys.includes(error.code)) {
      sendError(res, 503, 'SERVICE_UNAVAILABLE', 'The sign-in could not be checked with FUDI');
    } else {
      sendError(res, 401, 'UNAUTHENTICATED', 'Sign in with FUDI first');
    }
    return;
  }
  next();
}
