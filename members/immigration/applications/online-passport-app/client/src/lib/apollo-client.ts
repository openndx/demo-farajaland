/**
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (c) 2026 Lanka Software Foundation
 */

import { ApolloClient, ApolloLink, HttpLink, InMemoryCache } from "@apollo/client";
import { SetContextLink } from "@apollo/client/link/context";
import { authHeader } from "@opennsw/auth";
import type { UserManager } from "oidc-client-ts";

/** Creates the client that queries the app's server as the signed-in citizen. */
export function createApolloClient(userManager: UserManager) {
  // Read for each request, because the access token changes when it is renewed
  const citizenToken = new SetContextLink(async ({ headers }) => ({
    headers: { ...headers, ...(await authHeader(userManager)) },
  }));

  return new ApolloClient({
    link: ApolloLink.from([citizenToken, new HttpLink({ uri: "/api/graphql" })]),
    cache: new InMemoryCache(),
  });
}
