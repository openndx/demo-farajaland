/**
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (c) 2026 Lanka Software Foundation
 */

import { Router, Request, Response } from 'express';
import axios from 'axios';
import { BREAK, DocumentNode, Kind, parse, print, visit } from 'graphql';
import { sendError } from '../errors';
import { tokenManager } from '../middleware/auth';
import { requireCitizen } from '../middleware/citizen';

const router = Router();

router.post('/graphql', requireCitizen, async (req: Request, res: Response) => {
  const { nic } = res.locals;
  const { query, variables } = req.body ?? {};

  let document: DocumentNode;
  try {
    document = parse(query);
  } catch {
    sendError(res, 400, 'BAD_REQUEST', 'The query is missing or is not valid GraphQL');
    return;
  }

  if (variables?.nic !== nic || !takesOnlyNic(document)) {
    sendError(res, 403, 'FORBIDDEN', 'A citizen can only ask for their own details');
    return;
  }

  try {
    // Get OAuth2 token
    const token = await tokenManager.getToken();

    // Forward what was checked above, and nothing else of the request
    const response = await axios.post(
      process.env.NDX_GRAPHQL_API_URL || '',
      {
        query: print(document),
        variables: { nic }
      },
      {
        headers: {
          'Content-Type': 'application/json',
          'Authorization': `Bearer ${token}`
        },
      }
    );

    res.json(response.data);
  } catch (error: any) {
    console.error('GraphQL proxy error:', error.response?.data || error.message);

    // Here, 401 and 403 are about the citizen's sign-in. The exchange's are
    // about this app's own token, so they become 502.
    const status = error.response?.status || 500;
    sendError(
      res,
      status === 401 || status === 403 ? 502 : status,
      error.response?.data?.errors?.[0]?.extensions?.code || 'INTERNAL_SERVER_ERROR',
      error.response?.data?.errors?.[0]?.message || 'GraphQL request failed'
    );
  }
});

/** Whether every argument in the query is the variable $nic, so that it names no one else. */
function takesOnlyNic(document: DocumentNode): boolean {
  let only = true;
  visit(document, {
    Argument({ value }) {
      if (value.kind !== Kind.VARIABLE || value.name.value !== 'nic') {
        only = false;
        return BREAK;
      }
    },
  });
  return only;
}

export default router;
