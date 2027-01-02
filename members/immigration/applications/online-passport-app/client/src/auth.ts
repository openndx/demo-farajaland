/**
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (c) 2027 Lanka Software Foundation
 */

import { createUserManager } from '@opennsw/auth';
import type { UserManager } from 'oidc-client-ts';
import { useAuth } from 'react-oidc-context';

/**
 * Creates the client that signs citizens in with FUDI. The app's server says
 * where FUDI is, because the browser code is built before that is known.
 */
export async function createFudiUserManager(): Promise<UserManager> {
  const response = await fetch('/api/config');
  if (!response.ok) {
    throw new Error(`/api/config returned HTTP ${response.status}`);
  }
  const { fudiUrl, fudiClientId } = await response.json();

  return createUserManager({
    authority: fudiUrl,
    clientId: fudiClientId,
    redirectUri: `${window.location.origin}/apply`,
    postLogoutRedirectUri: window.location.origin,
    scopes: ['openid', 'profile', 'email', 'nic'],
    // Keeps the page that only redirects to FUDI out of the tab's history, so that Back leaves FUDI
    userSettings: { redirectMethod: 'replace' },
  });
}

interface Citizen {
  nic: string;
  email?: string;
  fullName: string;
}

/** The signed-in citizen, from the ID token that FUDI issued, or null. */
export function useCitizen(): Citizen | null {
  const { isAuthenticated, user } = useAuth();
  if (!isAuthenticated || !user) {
    return null;
  }

  const { nic, email, given_name, family_name } = user.profile;
  return {
    // Every citizen in FUDI has a NIC
    nic: nic as string,
    email,
    // but the names are optional there
    fullName: [given_name, family_name].filter(Boolean).join(' '),
  };
}
