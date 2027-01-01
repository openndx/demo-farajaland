# Online Passport Application

The Immigration Department's passport application form, the data consumer in the Farajaland demo. The citizen signs in with [FUDI](../../../../fudi/README.md), the citizens' identity provider. When they click **Load My Details**, the app asks the exchange for their details in one GraphQL query and fills in the form from the answer. They first approve the sharing in the Consent Portal.

The app has two parts, each with its versions in its own `package.json`:

- **`client/`**: the React app, built with Vite, TypeScript, Tailwind CSS, shadcn/ui and Apollo Client. It signs the citizen in with [`@opennsw/auth`](https://github.com/OpenNSW/ui-packages/tree/main/packages/auth) and `react-oidc-context`.
- **`server/`**: an Express server. It serves the built client, and passes the client's GraphQL queries to the exchange with the app's own token.

## How It Uses the Exchange

1. **The citizen signs in with FUDI.** The form, `/apply`, sends a visitor who isn't signed in to FUDI's sign-in page, and FUDI returns them to the form.
   - The app is the client `PASSPORT_APP` in FUDI, and uses the authorization code flow with PKCE.
   - It takes the citizen's NIC, name and email address from the ID token.
   - It keeps the tokens in the browser's session storage, and renews them before they expire.
   - If the sign-in fails, the form shows the error and **Try again**.
2. **Load My Details** sends the `GetPersonInfo` query for the citizen's NIC to the server's `POST /api/graphql`, with their access token. The query asks for:
   - `fullName`, `name`, `otherNames`, `address`, `profession`, `dateOfBirth` and `sex`;
   - `birthInfo` (`birthRegistrationNumber`, `birthPlace`, `district`).
3. **The server checks the query, and forwards it.**
   - It accepts only a token that FUDI issued for this app, and a query for the NIC in that token. [Endpoints](#endpoints) lists what it refuses.
   - It gets a token of its own from `TOKEN_URL` with the client credentials grant, and keeps it until 30 seconds before it expires.
   - It forwards the query to `NDX_GRAPHQL_API_URL` with its own token. Nothing about the citizen goes with the query except the NIC in it.
4. **The citizen gives consent.** If the answer's first error has the code `CE_NOT_APPROVED`:
   - The client opens the error's `consentPortalUrl` in a new tab, which the browser's pop-up blocker may stop.
   - The citizen signs in to the Consent Portal, where FUDI asks for their password again, and approves or rejects.
   - The portal posts the message `consentGranted` to the app either way. On that message, the app waits 500 ms and sends the query again.

   After a rejection, that query opens a new consent request in another new tab ([#94](https://github.com/openndx/demo-farajaland/issues/94)).

5. **The form fills in** from the answer's data. If the server refuses the citizen's token with HTTP 401, the app sends them to FUDI to sign in again. Any other error, or an answer without `personInfo`, shows a notification instead.

**Sign out**, in the header, removes the tokens and the submitted application from the browser, and signs the citizen out of FUDI.

The other screens don't call the exchange:

- the rest of the application form;
- a simulated payment (`/payment`);
- a confirmation page (`/success`), which offers a download shaped like a W3C verifiable credential, with a placeholder signature;
- application tracking (`/status`).

## Running

In the Farajaland stack, `members/run-member-services.sh` runs the published image with the settings below; see [Member services](../../../README.md).

The two ways below need the rest of the stack, and port 3000. So start the stack, then stop its own passport app:

```bash
docker stop online-passport-app
```

### With Docker

In Bash, from this folder. `scripts/settings.sh` reads each setting as `init.sh` does: from your shell if it's set there, otherwise from `ndx/.env`.

```bash
. ../../../../scripts/settings.sh
setting GATEWAY_PORT 9081
setting OE_AUDIENCE http://api.openndx.local
setting PASSPORT_CLIENT_SECRET 1234
setting FUDI_URL http://localhost:8091
setting FUDI_INTERNAL_URL http://host.docker.internal:8091
docker build -t farajaland/online-passport-app:local .
docker run --rm -p 3000:3000 \
  --add-host=host.docker.internal:host-gateway \
  -e "TOKEN_URL=http://host.docker.internal:${GATEWAY_PORT}/oauth2/token" \
  -e "NDX_GRAPHQL_API_URL=http://host.docker.internal:${GATEWAY_PORT}/public/graphql" \
  -e "TOKEN_RESOURCE=${OE_AUDIENCE}" \
  -e CLIENT_ID=passport-app -e "CLIENT_SECRET=${PASSPORT_CLIENT_SECRET}" \
  -e "FUDI_URL=${FUDI_URL}" -e "FUDI_JWKS_URL=${FUDI_INTERNAL_URL}/oauth2/jwks" \
  -e FUDI_CLIENT_ID=PASSPORT_APP \
  farajaland/online-passport-app:local
```

### For Development

With Node.js 20.19 or later, or 22.12 or later (Vite's requirement):

1. Let FUDI return citizens to the Vite dev server, which has another address. From the repository root:

   ```bash
   PASSPORT_APP_URL=http://localhost:5174 docker compose -f fudi/compose.yml up -d --force-recreate --wait fudi
   ```

   FUDI accepts only that address until you run the command again without `PASSPORT_APP_URL`.

2. Put the [settings](#settings) in `server/.env`. Outside Docker, the stack is on `localhost`:

   ```dotenv
   TOKEN_URL=http://localhost:9081/oauth2/token
   NDX_GRAPHQL_API_URL=http://localhost:9081/public/graphql
   CLIENT_ID=passport-app
   CLIENT_SECRET=1234
   FUDI_URL=http://localhost:8091
   FUDI_JWKS_URL=http://localhost:8091/oauth2/jwks
   FUDI_CLIENT_ID=PASSPORT_APP
   ```

3. Start both parts, from this folder:

   ```bash
   npm install
   (cd client && npm install)
   (cd server && npm install)
   npm run dev
   ```

The commands in `package.json`:

- **`npm run dev`** starts the Vite dev server on <http://localhost:5174>, which passes `/api` to the Express server on port 3000.
- **`npm run build`** builds both parts.
- **`npm start`** serves the built app on the server's port.

## Settings

The server reads these from its environment, or from a `.env` file in its working directory:

| Variable              | Default                    | Meaning                                                                                                                     |
| --------------------- | -------------------------- | --------------------------------------------------------------------------------------------------------------------------- |
| `PORT`                | `3000`                     | The port the server listens on.                                                                                             |
| `TOKEN_URL`           | none                       | The token endpoint. In the stack, the API gateway's `/oauth2/token`.                                                        |
| `CLIENT_ID`           | none                       | The app's client ID, sent with its secret in HTTP Basic. In the stack, `passport-app`.                                      |
| `CLIENT_SECRET`       | none                       | The app's client secret. In the stack, `PASSPORT_CLIENT_SECRET` in `ndx/.env`.                                              |
| `TOKEN_RESOURCE`      | `http://api.openndx.local` | The resource the token is for: the Orchestration Engine's audience. In the stack, `OE_AUDIENCE` in `ndx/.env`.              |
| `TOKEN_SCOPE`         | `getdata`                  | The scope the token asks for.                                                                                               |
| `NDX_GRAPHQL_API_URL` | none                       | The exchange's GraphQL endpoint. In the stack, the API gateway's `/public/graphql`.                                         |
| `FUDI_URL`            | none                       | FUDI's address in the browser, which is also the issuer of its tokens. In the stack, `FUDI_URL` in `ndx/.env`.              |
| `FUDI_JWKS_URL`       | none                       | Where the server gets the keys that check FUDI's tokens. In the stack, `/oauth2/jwks` at `FUDI_INTERNAL_URL` in `ndx/.env`. |
| `FUDI_CLIENT_ID`      | none                       | The app's client ID in FUDI, which is also the audience of the citizen's tokens. In the stack, `PASSPORT_APP`.              |

The server doesn't start without the three `FUDI_*` settings. Without `TOKEN_URL`, `CLIENT_ID` or `CLIENT_SECRET`, every query fails.

## Endpoints

The server answers:

- **`POST /api/graphql`** forwards the request's `query` with the variable `nic`, and returns the exchange's answer as it is, errors included. The request carries the citizen's access token from FUDI as a bearer token. The server answers these itself:

  | Status | Code                    | When                                                                                           |
  | ------ | ----------------------- | ---------------------------------------------------------------------------------------------- |
  | 401    | `UNAUTHENTICATED`       | The token is missing or has expired, or FUDI didn't issue it as an access token for this app.  |
  | 503    | `SERVICE_UNAVAILABLE`   | FUDI's keys can't be fetched, so the token can't be checked.                                   |
  | 400    | `BAD_REQUEST`           | The query is missing, or isn't valid GraphQL.                                                  |
  | 403    | `FORBIDDEN`             | The variable `nic` isn't the NIC in the token, or the query has an argument that isn't `$nic`. |
  | 500    | `INTERNAL_SERVER_ERROR` | The app's own token can't be fetched, or the exchange can't be reached.                        |

  If the exchange answers with an HTTP error, the server returns that status, with the exchange's first error message and code, or `GraphQL request failed` and `INTERNAL_SERVER_ERROR`. But 401 and 403 become 502, because they are about the app's own token, not the citizen's.

- **`GET /api/config`** tells the client where to sign the citizen in: `{"fudiUrl":"http://localhost:8091","fudiClientId":"PASSPORT_APP"}`.
- **`GET /api/health`** returns the server's status and the time, such as `{"status":"ok","timestamp":"2026-12-16T14:36:15.444Z"}`.
- **Any other path** serves the client from `client/dist`, with `index.html` for the app's own routes.

## Tests

`npm test` in `server/` checks what the server accepts, refuses and forwards, with stand-ins for FUDI and the exchange. CI runs it on every pull request. The client has no tests. `npm run lint` in `client/` runs ESLint; CI doesn't run it.

## License

Apache-2.0, as for the [whole repository](../../../../LICENSE).

## Releasing a New Image

See [Releasing a member image](../../../README.md#releasing-a-member-image).
