# Online Passport Application

The Immigration Department's passport application form, the data consumer in the Farajaland demo. When the applicant clicks **Load My Details**, the app asks the exchange for their details in one GraphQL query and fills in the form from the answer. The applicant first approves the sharing in the Consent Portal.

The app has two parts, each with its versions in its own `package.json`:

- **`client/`**: the React app, built with Vite, TypeScript, Tailwind CSS, shadcn/ui and Apollo Client.
- **`server/`**: an Express server. It serves the built client, and passes the client's GraphQL queries to the exchange with the app's own token.

## How It Uses the Exchange

1. **Sign-in is a mock.** The FUDI number (`3434 3434 3434`) and the one-time code (`232323`) are filled in, and no identity provider is called, [FUDI](../../../../fudi/README.md) included. The app stores a fixed applicant, Suresh Fernando, NIC `FL-4829105736`, in the browser's local storage as `fudi_user`. `/apply` sends a visitor without it to `/login`.
2. **Load My Details** sends the `GetPersonInfo` query for that NIC to the server's `POST /api/graphql`. The query asks for:
   - `fullName`, `name`, `otherNames`, `address`, `profession`, `dateOfBirth` and `sex`;
   - `birthInfo` (`birthRegistrationNumber`, `birthPlace`, `district`).
3. **The server forwards the query.**
   - It gets an access token from `TOKEN_URL` with the client credentials grant, and keeps it until 30 seconds before it expires.
   - It forwards the query to `NDX_GRAPHQL_API_URL` with that token.
   - Nothing about the applicant goes with the query except the NIC in it. The server itself has no sign-in ([#94](https://github.com/openndx/demo-farajaland/issues/94)).
4. **The applicant gives consent.** If the answer's first error has the code `CE_NOT_APPROVED`:
   - The client opens the error's `consentPortalUrl` in a new tab, which the browser's pop-up blocker may stop.
   - The citizen signs in to the Consent Portal and approves or rejects.
   - The portal posts the message `consentGranted` to the app either way. On that message, the app waits 500 ms and sends the query again.

   After a rejection, that query opens a new consent request in another new tab ([#94](https://github.com/openndx/demo-farajaland/issues/94)).

5. **The form fills in** from the answer's data. Any other error, or an answer without `personInfo`, shows a notification instead.

The other screens don't call the exchange:

- the rest of the application form;
- a simulated payment (`/payment`);
- a confirmation page (`/success`), which offers a download shaped like a W3C verifiable credential, with a placeholder signature;
- application tracking (`/status`).

## Running

In the Farajaland stack, `members/run-member-services.sh` runs the published image with the settings below; see [Member services](../../../README.md).

With Docker, while the stack runs, in Bash from this folder. `scripts/settings.sh` reads each setting as `init.sh` does: from your shell if it's set there, otherwise from `ndx/.env`.

```bash
. ../../../../scripts/settings.sh
setting GATEWAY_PORT 9081
setting OE_AUDIENCE http://api.openndx.local
setting PASSPORT_CLIENT_SECRET 1234
docker build -t farajaland/online-passport-app:local .
docker run --rm -p 3000:3000 \
  --add-host=host.docker.internal:host-gateway \
  -e "TOKEN_URL=http://host.docker.internal:${GATEWAY_PORT}/oauth2/token" \
  -e "NDX_GRAPHQL_API_URL=http://host.docker.internal:${GATEWAY_PORT}/public/graphql" \
  -e "TOKEN_RESOURCE=${OE_AUDIENCE}" \
  -e CLIENT_ID=passport-app -e "CLIENT_SECRET=${PASSPORT_CLIENT_SECRET}" \
  farajaland/online-passport-app:local
```

For development, with Node.js 20.19 or later, or 22.12 or later (Vite's requirement):

```bash
npm install
(cd client && npm install)
(cd server && npm install)
npm run dev
```

- **`npm run dev`** starts the Vite dev server on <http://localhost:5174>, which passes `/api` to the Express server on port 3000.
- **`npm run build`** builds both parts.
- **`npm start`** serves the built app on the server's port.

## Settings

The server reads these from its environment, or from a `.env` file in its working directory:

| Variable              | Default                    | Meaning                                                                                                        |
| --------------------- | -------------------------- | -------------------------------------------------------------------------------------------------------------- |
| `PORT`                | `3000`                     | The port the server listens on.                                                                                |
| `TOKEN_URL`           | none                       | The token endpoint. In the stack, the API gateway's `/oauth2/token`.                                           |
| `CLIENT_ID`           | none                       | The app's client ID, sent with its secret in HTTP Basic. In the stack, `passport-app`.                         |
| `CLIENT_SECRET`       | none                       | The app's client secret. In the stack, `PASSPORT_CLIENT_SECRET` in `ndx/.env`.                                 |
| `TOKEN_RESOURCE`      | `http://api.openndx.local` | The resource the token is for: the Orchestration Engine's audience. In the stack, `OE_AUDIENCE` in `ndx/.env`. |
| `TOKEN_SCOPE`         | `getdata`                  | The scope the token asks for.                                                                                  |
| `NDX_GRAPHQL_API_URL` | none                       | The exchange's GraphQL endpoint. In the stack, the API gateway's `/public/graphql`.                            |

Without `TOKEN_URL`, `CLIENT_ID` or `CLIENT_SECRET`, every query fails. The client reads `VITE_API_URL` when it's built; its default, `/api`, is the server that serves it.

## Endpoints

The server answers:

- **`POST /api/graphql`** forwards the request's `query` and `variables` and returns the exchange's answer as it is, errors included.
  - If the token can't be fetched, the server returns HTTP 500.
  - If the exchange answers with an HTTP error, the server returns that status.
  - Either way, the body is one error: the exchange's first error message and code, or `GraphQL request failed` and `INTERNAL_SERVER_ERROR`.
- **`GET /api/health`** returns the server's status and the time, such as `{"status":"ok","timestamp":"2026-12-16T14:36:15.444Z"}`.
- **Any other path** serves the client from `client/dist`, with `index.html` for the app's own routes.

[The walkthrough](../../../../docs/WALKTHROUGH.md#8-the-same-through-the-api) shows a query through `POST /api/graphql`, before and after consent.

## Tests

The app has no tests. `npm run lint` in `client/` runs ESLint; CI doesn't run it.

## License

Apache-2.0, as for the [whole repository](../../../../LICENSE).

## Releasing a New Image

See [Releasing a member image](../../../README.md#releasing-a-member-image).
