# Farajaland

[![License](https://img.shields.io/github/license/openndx/demo-farajaland)](LICENSE)

Farajaland is a demo of [OpenNDX](https://github.com/openndx/openndx), an open-source data exchange platform by Lanka Software Foundation, deployed for a fictional country.

- **What runs.** The exchange runs in Docker Compose. It serves data from two member organizations, the Identity Registry and the Civil Registry, to a third, the Immigration Department, whose online passport application fills itself in with a citizen's details once the citizen consents. A fourth member, the Vehicle Registry, isn't connected to the exchange.
- **Who signs in.** Citizens sign in with their Farajaland Unique Digital Identity (FUDI), from an identity provider of its own outside the exchange.
- **Demo data.** All the data is fictional, and the secrets in [`ndx/.env`](ndx/.env) and [`fudi/.env`](fudi/.env) are local demo values.
- **Version.** [`ndx/compose.yml`](ndx/compose.yml) pins the OpenNDX version the stack runs.

## Members

| Member                 | Role                                                       | Service                                                   | Docs                                                                                                                                                                 |
| ---------------------- | ---------------------------------------------------------- | --------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Identity Registry      | Provides identity records                                  | A REST API, with a GraphQL data integrator in front of it | [API](members/identity-registry/data-sources/identity-registry-api/README.md), [adapter](members/identity-registry/data-sources/identity-registry-adapter/README.md) |
| Civil Registry         | Provides birth registrations                               | A GraphQL API                                             | [README](members/civil-registry/data-sources/civil-registry-api/README.md)                                                                                           |
| Immigration Department | Uses the data                                              | The online passport app                                   | [README](members/immigration/applications/online-passport-app/README.md)                                                                                             |
| Vehicle Registry       | Holds vehicle registrations; not connected to the exchange | A GraphQL API                                             | [README](members/vehicle-registry/data-sources/vehicle-registry-api/README.md)                                                                                       |

## What the Demo Shows

Suresh Fernando, a citizen, applies for a passport online.

1. The passport app asks the exchange for his details in one GraphQL query.
2. The first answer asks for his consent, which he gives in the Consent Portal after he signs in with FUDI.
3. The next answer has his details from both registries, and the form fills itself in.

[The walkthrough](docs/WALKTHROUGH.md) takes you through it, and [Architecture](docs/ARCHITECTURE.md) shows what happens inside.

## Quick Start

With Docker (Compose v2), Bash, curl and jq:

```bash
git clone https://github.com/openndx/demo-farajaland.git
cd demo-farajaland
./init.sh
```

Once it reports that all services are running, open the passport app at <http://localhost:3000>. Ctrl+C stops everything. [Setting up Farajaland](docs/SETUP.md) has the details.

## Documentation

[docs/README.md](docs/README.md) lists every document.

## Get Help

Ask a question, about this demo or about OpenNDX, in [OpenNDX's GitHub Discussions](https://github.com/openndx/openndx/discussions). Report a problem with this demo in an [issue](https://github.com/openndx/demo-farajaland/issues/new/choose).

## Contributing

Contributions are welcome. Before your first pull request can be merged, you need to sign the Lanka Software Foundation Contributor License Agreement. [CONTRIBUTING.md](CONTRIBUTING.md) explains it, and the rules for code and docs.

## Security

Report a vulnerability privately, as [SECURITY.md](SECURITY.md) describes.

## License

[Apache-2.0](LICENSE)
