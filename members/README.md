# Member services

The member organizations of Farajaland's exchange run these services. Three provide data, which the exchange's Orchestration Engine queries, and one consumes it. [`run-member-services.sh`](run-member-services.sh) runs them with `docker run`, outside the exchange's Docker Compose project, as each organization runs its own systems.

| Member                 | Service                   | What it does                                                                                               | Docs                                                                         |
| ---------------------- | ------------------------- | ---------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------- |
| Identity Registry      | Identity Registry API     | A REST API that returns a person's identity record                                                         | [README](identity-registry/data-sources/identity-registry-api/README.md)     |
| Identity Registry      | Identity Registry Adapter | The data integrator in front of the Identity Registry API: it serves GraphQL to the exchange               | [README](identity-registry/data-sources/identity-registry-adapter/README.md) |
| Civil Registry         | Civil Registry API        | A GraphQL API that returns a person's birth registration                                                   | [README](civil-registry/data-sources/civil-registry-api/README.md)           |
| Immigration Department | Online passport app       | The data consumer: a passport application form that fills itself from the exchange                         | [README](immigration/applications/online-passport-app/README.md)             |
| Vehicle Registry       | Vehicle Registry API      | A GraphQL API of vehicle registrations. It isn't connected to the exchange, and the script doesn't run it. | [README](vehicle-registry/data-sources/vehicle-registry-api/README.md)       |

## Running the services

`./init.sh` runs `run-member-services.sh all` once the exchange is up, and stops the services when it exits. It also passes the passport app its client ID and secret, as `M2M_CLIENT_ID` and `M2M_CLIENT_SECRET`.

To run them on their own, from the repository root:

```bash
./members/run-member-services.sh all      # or one service, such as civil-registry
./members/run-member-services.sh status
./members/run-member-services.sh stop
```

`./members/run-member-services.sh help` lists every command and setting.

- **Containers.**
  - Each service runs in a container named after it, with `--restart unless-stopped`.
  - Its host port is published on every network interface.
  - The containers keep running after the script exits normally.
  - Ctrl+C or a `TERM` signal while the script runs stops the containers it started; `stop` stops them all.
- **Mock data.** The providers read their mock data from this checkout, mounted read-only, so editing it needs no new image:
  - the Identity Registry API reads its `mock_data.json` and `Config.toml`;
  - the Civil Registry API reads its `mock_data.json`.
- **Passport app.** It reaches the exchange through the API gateway at `host.docker.internal`, on `GATEWAY_PORT`, and asks for tokens with `OE_AUDIENCE` as the resource. The script also passes it FUDI's address, as `FUDI_URL` for the browser and `FUDI_INTERNAL_URL` for the container. Outside `init.sh`, set `M2M_CLIENT_ID` and `M2M_CLIENT_SECRET` in the shell first; otherwise the app starts without credentials and every query fails.

## Settings

The script reads its settings from the environment, then from [`ndx/.env`](../ndx/.env), whose "Member services" section sets them:

- **`*_BUILD_LOCAL`**
  - `true` builds that service's image from this checkout, tagged `farajaland/<name>:local`, on every start. Docker compiles the Ballerina services, so no local Ballerina is needed.
  - `false` pulls the published image.
  - Any other value stops the script with an error.
- **`*_IMAGE`** is the published image to pull. The tags it pins are the services' versions. If the pull fails, the script runs the copy of that image already in the local image cache. If there is no copy, it stops with an error, and suggests setting `*_BUILD_LOCAL` to `true`.
- **`*_PORT`** is the service's host port; the container keeps its own port.
  - A value that isn't a port number stops the script with an error.
  - The Orchestration Engine reaches the providers on these ports too, so change them in `ndx/.env` and restart with `./init.sh`.

## Releasing a member image

[`.github/workflows/release-images.yml`](../.github/workflows/release-images.yml) builds a member image for `linux/amd64` and `linux/arm64`, and publishes it as `ghcr.io/openndx/<image>:<version>`.

1. **Start the workflow.** Either:
   - push a tag named `<image>/<version>`, such as `civil-registry-api/v0.4.0`; or
   - run **Release member images** from the Actions tab.

   The image is one of:
   - `identity-registry-api`
   - `identity-registry-adapter`
   - `civil-registry-api`
   - `vehicle-registry-api`
   - `online-passport-app`

   The version looks like `v1.2.3`; otherwise the workflow fails. Push each tag on its own: GitHub starts no workflow for a push of more than three tags.

   ```bash
   git tag civil-registry-api/v0.4.0
   git push origin civil-registry-api/v0.4.0
   ```

2. **Pin the new image.** For a service the script runs, update the image in `ndx/.env` and the matching default in `run-member-services.sh`. The Vehicle Registry has no pin in either.
3. **Make a first release public.** The first release of an image creates its package on GitHub. If the package starts private, an organization owner makes it public; otherwise the image can't be pulled without signing in.
