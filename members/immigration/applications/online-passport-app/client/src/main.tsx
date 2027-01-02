/**
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (c) 2026 Lanka Software Foundation
 */

import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import { ApolloProvider } from '@apollo/client/react'
import { AuthProvider } from 'react-oidc-context'
import './index.css'
import App from './App.tsx'
import { createFudiUserManager } from './auth'
import { createApolloClient } from './lib/apollo-client'

const root = createRoot(document.getElementById('root')!)

// Back can bring a page from the browser's cache, with the details of a citizen who has signed out since
window.addEventListener('pageshow', (event) => {
  if (event.persisted) {
    window.location.reload()
  }
})

// However a sign-in ends, the next citizen in this tab doesn't see the last one's application
const removeApplication = () => sessionStorage.removeItem('submitted_application')

const onSignin = () => {
  removeApplication()
  // Takes FUDI's one-time sign-in code out of the address, so that a reload doesn't send it again
  window.history.replaceState({}, document.title, window.location.pathname)
}

createFudiUserManager()
  .then((userManager) => {
    userManager.events.addUserUnloaded(removeApplication)
    root.render(
      <StrictMode>
        <AuthProvider userManager={userManager} onSigninCallback={onSignin}>
          <ApolloProvider client={createApolloClient(userManager)}>
            <App />
          </ApolloProvider>
        </AuthProvider>
      </StrictMode>,
    )
  })
  .catch((error) => {
    console.error('The app could not start:', error)
    root.render(
      <div className="min-h-screen bg-background flex items-center justify-center">
        <p>The application could not start. Reload the page to try again.</p>
      </div>,
    )
  })
