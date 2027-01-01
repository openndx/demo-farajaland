/**
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (c) 2027 Lanka Software Foundation
 */

import { Response } from 'express';

/** Answers with one error, in the shape of a GraphQL response. */
export function sendError(res: Response, status: number, code: string, message: string): void {
  res.status(status).json({ errors: [{ message, extensions: { code } }] });
}
