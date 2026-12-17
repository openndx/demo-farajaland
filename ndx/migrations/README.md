# Database Migrations

PostgreSQL holds one database per service: `pdp_db` for the Policy Decision Point, `ce_db` for the Consent Engine and `audit_db` for the audit service. Their names are set in [`ndx/.env`](../.env). On every `docker compose up`, the one-shot `migrate` service prepares them before those services start.

`migrate` runs the `migrate` command from [OpenNSW/tools](https://github.com/OpenNSW/tools/tree/main/migrator), at the version that [`Dockerfile`](Dockerfile) pins, and [`run.sh`](run.sh) takes three steps:

1. It creates any database that is missing.
2. It applies each service's pending migrations from `<service>/`, and records them in that database's `__migrations` table.
3. It loads the demo data in [`pdp/seed/demo.sql`](pdp/seed/demo.sql). The seed inserts only rows that are missing, so it never overwrites a change made through the PDP's API.

The audit service creates its own tables, so `migrate` creates only its database.

```text
ndx/migrations/
├── Dockerfile                    # the migrate tool, on a postgres image for psql
├── config.yaml                   # the tool's connection settings, read from the environment
├── run.sh                        # the three steps above
├── pdp/
│   ├── 000001_initial_schema.sql
│   └── seed/demo.sql             # the demo field policies and the passport app's grants
└── ce/
    └── 000001_initial_schema.sql
```

To see which migrations are applied, run `docker compose run --rm migrate status` in `ndx/`:

```text
== pdp migrations (pdp_db)
VERSION    NAME                                     STATUS     APPLIED AT
---------------------------------------------------------------------------
1          initial_schema                           applied    2026-12-16T14:39:09Z
== ce migrations (ce_db)
VERSION    NAME                                     STATUS     APPLIED AT
---------------------------------------------------------------------------
1          initial_schema                           applied    2026-12-16T14:39:09Z
```

## Adding a Migration

Add the next numbered file to the service's folder, such as `pdp/000002_add_example.sql`:

- **Blocks.** Put the schema change under `-- @UP` and the statements that undo it under `-- @DOWN`.
- **Numbering.** Versions run 000001, 000002 and so on, with no gaps.
- **Applied migrations.** Don't change the SQL of a migration that has been applied. The tool never runs it again, so the change wouldn't reach existing databases.
- **Rolling back.** To roll back a service's last migration, run `docker compose run --rm migrate down pdp`, or `down ce`, in `ndx/`.
- **No rebuild.** Compose mounts this folder, so a change to the SQL needs no image rebuild.

## Demo Field Policies and Grants

The seed gives each of the ten demo fields a field policy that needs both an access grant and the citizen's consent. It gives the passport application, `passport-app`, an access grant to each field.

- **Expiry.** Each grant expires `DEMO_ACCESS_GRANT_TTL` after it's seeded. That is a PostgreSQL interval, set in `ndx/.env` to `1 year`. If the value isn't a valid interval, the seed fails before it writes anything.
- **Seeded once.** Later runs leave existing grants as they are, including revoked and expired ones.
- **Starting over.** With `CLEAN_START=true`, the default, `init.sh` removes the volumes when it stops, so the next run seeds new grants. A run that follows one with `CLEAN_START=false` starts with the volumes that run kept, and their grants. If you keep the volumes for longer than the TTL, the passport application's queries get `PDP_NOT_ALLOWED` ("Access expired"). To start over, stop the stack and run `docker compose down -v` in `ndx/`. Like `init.sh`'s default stop, that removes every volume: the databases, ThunderID's data and signing keys (`thunderid-db`, `thunderid-certs`, `thunderid-secrets`), and the gateway's (`gateway-data`, `gateway-keys`).
