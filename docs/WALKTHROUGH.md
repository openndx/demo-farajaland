# Walkthrough

Follow a passport application that fills itself in from the exchange. You sign in to the passport app, ask for your details, give consent in the Consent Portal, and watch the form fill in. Then you revoke and deny consent, look at the records the exchange keeps, and send the same query through the API. [Architecture](ARCHITECTURE.md#how-a-query-is-answered) describes what happens inside.

## Before You Start

- **The stack.** Start it with `./init.sh`, as [SETUP.md](SETUP.md) describes. The addresses below use the default ports from `ndx/.env`.
- **A browser** on the same machine that allows pop-ups from <http://localhost:3000>, since the app opens the Consent Portal in a new tab. A private window keeps an earlier sign-in from being reused.
- **The demo citizen's password.** It is `MOCK_USER_PASSWORD` in [`fudi/.env`](../fudi/.env), which `init.sh` prints when it starts.
- **No approved consent.** If the volumes were kept from an earlier run (`CLEAN_START=false`), an approval may still be valid, and **Load My Details** then fills in the form without asking. Revoke it first, as step 5 describes.
- **Bash, for the commands.** Run them from the repository root. Those that read a setting use `scripts/settings.sh`, which reads it as `init.sh` does: from your shell if it's set there, otherwise from `ndx/.env`.

## 1. Sign In to the Passport App

Open <http://localhost:3000/login>. The sign-in is a mock that calls no identity provider, [FUDI](../fudi/README.md) included, and the FUDI number and the one-time code are filled in. Click **Continue**, then **Complete Login**. The application form opens for Suresh Fernando, whose NIC is `FL-4829105736`.

## 2. Ask for Your Details

On the form, click **Load My Details**. The app asks the exchange for Suresh's details. He hasn't given consent, so the exchange asks for it, and the app opens the Consent Portal in a new tab.

## 3. Sign In to the Consent Portal

In the new tab, click **Sign In**. The portal sends you to FUDI, where citizens' accounts are. On FUDI's sign-in page, enter the username `suresh` and the demo citizen's password, then click **Sign In**. The Consent Portal shows the request: `passport-app` is requesting access to the ten fields of the query, by their display names, such as Full Name and Birth Date.

## 4. Approve

Click **Approve**. The portal says "Your consent has been processed successfully." and closes the tab three seconds later. The passport app sends its query again, fills in the form, and shows "Details loaded successfully":

| Form field                                     | From                                | Provider          |
| ---------------------------------------------- | ----------------------------------- | ----------------- |
| NIC                                            | The sign-in                         | None              |
| Surname                                        | The last word of `fullName`         | Identity Registry |
| Other names                                    | `otherNames`                        | Identity Registry |
| Permanent address                              | `address`                           | Identity Registry |
| Profession                                     | `profession`                        | Identity Registry |
| Date of birth                                  | `dateOfBirth`                       | Civil Registry    |
| Sex                                            | `sex`                               | Civil Registry    |
| Birth certificate number                       | `birthInfo.birthRegistrationNumber` | Civil Registry    |
| Place of birth                                 | `birthInfo.birthPlace`              | Civil Registry    |
| District, and the birth certificate's district | `birthInfo.district`                | Civil Registry    |

The consent lasts one hour ([Architecture](ARCHITECTURE.md#data-and-policies)). While it lasts, **Load My Details** fills in the form without opening the Consent Portal.

## 5. Revoke the Consent

1. Open <http://localhost:5173/consents>, and sign in if asked.
2. Select **All**, and open **passport-app**.
3. Click **Revoke access**, then **Revoke access** again to confirm. The consent shows **Revoked**.
4. Back in the passport app, reload the page. The form is empty again, apart from the NIC. Click **Load My Details**.

The exchange asks for consent again, with a new request, and the app opens a new tab.

## 6. Deny

In the new tab, sign in if asked, and click **Deny**. The portal shows the same message as for an approval, and tells the app the same way, so the app sends its query again. The exchange answers with a new consent request, and the app opens another tab ([#94](https://github.com/openndx/demo-farajaland/issues/94)). Close it to stop.

## 7. The Records

The Consent Engine keeps every consent, so the steps above leave a record each:

```bash
. scripts/settings.sh
setting DB_USER exchange
setting CE_DB_NAME ce_db
docker compose -f ndx/compose.yml exec -T postgres psql -U "$DB_USER" -d "$CE_DB_NAME" \
  -c "SELECT owner_id, app_id, status, updated_at FROM consent_records ORDER BY updated_at DESC;"
```

```text
   owner_id    |    app_id    |  status  |          updated_at
---------------+--------------+----------+-------------------------------
 FL-4829105736 | passport-app | pending  | 2026-12-16 14:51:52.3502+00
 FL-4829105736 | passport-app | rejected | 2026-12-16 14:51:48.780599+00
 FL-4829105736 | passport-app | revoked  | 2026-12-16 14:51:40.004095+00
```

The audit service keeps the Orchestration Engine's audit records. Its API is on this machine only, and needs `ARGUS_API_KEY` from `ndx/.env` in an `X-API-Key` header; without it, the API answers HTTP 401.

```bash
. scripts/settings.sh
setting ARGUS_API_KEY test-audit-token
curl -sS -H "X-API-Key: ${ARGUS_API_KEY}" 'http://localhost:3001/api/audit-logs?limit=1' \
  | jq '{total, latest: (.logs[0] | {timestamp, eventType, status, actorId, targetId, applicationId: .metadata.requestMetadata.applicationId})}'
```

```json
{
  "total": 49,
  "latest": {
    "timestamp": "2026-12-16T14:53:00Z",
    "eventType": "POLICY_CHECK",
    "status": "SUCCESS",
    "actorId": "orchestration-engine",
    "targetId": "policy-decision-point",
    "applicationId": "passport-app"
  }
}
```

The records cover each query, policy check, consent check and provider fetch:

- each one names the application;
- they hold the query text, the fields asked for and the decision on each field;
- a consent check also holds the citizen's NIC.

No record holds a field's value.

## 8. The Same Through the API

The browser steps call the passport app's server, which gets a token and passes the query on. You can send the same query yourself:

```bash
NDX_QUERY='{"query": "query GetPersonInfo($nic: String!) { personInfo(nic: $nic) { fullName name otherNames address profession dateOfBirth sex birthInfo { birthRegistrationNumber birthPlace district } } }", "variables": {"nic": "FL-4829105736"}}'

curl -sS http://localhost:3000/api/graphql \
  -H 'Content-Type: application/json' \
  --data "$NDX_QUERY" | jq .
```

### Without Consent

The answer is HTTP 200, so read `errors` rather than the status:

```json
{
  "data": null,
  "errors": [
    {
      "extensions": {
        "code": "CE_NOT_APPROVED",
        "consentPortalUrl": "http://localhost:5173?consentId=9c5b3456-dbf4-4847-8657-866e28d9a673",
        "consentStatus": "pending"
      },
      "message": "Consent not approved"
    }
  ]
}
```

### After Approval

Open the `consentPortalUrl` in the browser, sign in and approve, then send the same request again:

```json
{
  "data": {
    "personInfo": {
      "address": "105 Main Street, Central City 10000",
      "birthInfo": {
        "birthPlace": "Central General Hospital",
        "birthRegistrationNumber": "BR1995001",
        "district": "Central"
      },
      "dateOfBirth": "1995-12-01",
      "fullName": "Suresh Fernando",
      "name": "Suresh Fernando",
      "otherNames": "Suresh",
      "profession": "Software Engineer",
      "sex": "Male"
    }
  }
}
```

### Directly, as a Consumer App

To send the query without the passport app's server, as any consumer app does:

1. Get a token with the passport app's client credentials.
2. Send the query to the gateway with that token.

```bash
. scripts/settings.sh
setting PASSPORT_CLIENT_SECRET 1234
setting OE_AUDIENCE http://api.openndx.local

TOKEN=$(curl -sS http://localhost:9081/oauth2/token \
  -u "passport-app:${PASSPORT_CLIENT_SECRET}" \
  --data-urlencode grant_type=client_credentials \
  --data-urlencode "resource=${OE_AUDIENCE}" \
  --data-urlencode scope=getdata | jq -r .access_token)

curl -sS http://localhost:9081/public/graphql \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  --data "$NDX_QUERY" | jq .
```

The answers are the same as through the passport app's server. Without a token, or with one that lacks the `getdata` scope, the gateway answers HTTP 401 with `{"error":"Unauthorized","message":"Authentication failed"}`.
