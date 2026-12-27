# devstack

Local databases and services in Docker. Everything is opt-in via profiles and configured from `.env`.

| Service | Profile | Default port(s) | Login |
|---|---|---|---|
| PostgreSQL 17 | `postgres` | 5432 | user `dev`, no password |
| PgBouncer | `pgbouncer` (starts postgres too) | 6432 | user `dev`, no password |
| MySQL 8.4 | `mysql` | 3306 | `dev` or `root`, no password |
| MongoDB 8.0 | `mongo` | 27017 | no auth |
| Redis 7.4 | `redis` | 6379 | no password |
| RabbitMQ 4.4 | `rabbitmq` | 5672, UI 15672 | `dev` / `dev` |
| MinIO (S3) | `minio` | S3 9000, console 9001 | `minioadmin` / `minioadmin` |
| RustFS (S3) | `rustfs` | S3 9010, console 9011 | `rustfsadmin` / `rustfsadmin` |
| Mailpit | `mailpit` | SMTP 1025, UI 8025 | — |
| Nginx + TLS | `nginx` | 80, 443 | — |
| Mongo Express | `mongo-express` (starts mongo too) | 8081 | — |
| RedisInsight | `redisinsight` (starts redis too) | 5540 | — |

The databases have **no passwords**. That is only safe because ports bind to `127.0.0.1`; don't set `BIND_IP=0.0.0.0` without adding passwords back. RabbitMQ, MinIO and RustFS cannot run without credentials, so they use the fixed values above.

## Quick start

```bash
./stack up                     # creates .env on first run, starts COMPOSE_PROFILES from .env
./stack up postgres redis      # start just these
./stack up all                 # everything
./stack urls                   # connection strings
./stack help
```

**Windows PowerShell:** use `.\stack.ps1` with the same commands (`.\stack.ps1 up`, `.\stack.ps1 sites` …). If scripts are blocked, run once: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`. Installing mkcert (`winget install FiloSottile.mkcert`) gives browser-trusted certificates; without it the certs are made with openssl in a small container.

Plain Compose works too: `docker compose --profile mysql up -d`.

## Customising

- **Ports, RAM limits, image versions** — `.env`. Images are pinned to exact versions; to upgrade, change the tag and run `./stack pull`.
- **Engine settings** — edit the file in `config/<service>/`, then `./stack restart <service>`.
- **First-boot setup** — drop `.sh`, `.sql` (or `.js` for Mongo) into `config/<service>/init/`. These only run on an empty volume; `./stack reset <service>` wipes and re-runs them. Extra DBs and Postgres extensions are already handled by `POSTGRES_EXTRA_DBS`, `POSTGRES_EXTENSIONS`, `MYSQL_EXTRA_DBS`.
- **Structural changes / new services** — `compose.override.yaml` (see the `.example`).

## Connecting your app

- **App on the host** → `localhost:<port>`.
- **App in its own compose project** → join the shared network and use service names as hosts:

```yaml
services:
  api:
    networks: [devstack]
    environment:
      DATABASE_URL: postgres://dev@postgres:5432/app
networks:
  devstack:
    external: true
```

## Local projects on `.local` domains (nginx)

1. Add `nginx` to `COMPOSE_PROFILES` in `.env`.
2. List your projects in `sites.txt` (created from `sites.example` on first use):

   ```
   shop    3000          # https://shop.local  -> your app on port 3000
   blog    5173          # https://blog.local  -> port 5173
   admin   myadmin:8080  # a container on the devstack network
   ```

3. Run `./stack sites` (Windows: `.\stack.ps1 sites`). It generates the nginx config, makes a certificate that lists every name, writes the names into your hosts file (Windows asks for admin rights) and reloads nginx. On Windows it also trusts the local CA. Run it again whenever you change `sites.txt`.

Admin tools are on `DEV_DOMAIN` (default `devstack.local`): `https://mail.devstack.local`, `rabbitmq.`, `minio.`, `rustfs.`, `mongo.`, `redis.`. `https://app.devstack.local` and `api.` go to `APP_UPSTREAM` / `API_UPSTREAM`.

Notes:
- Your app must listen on the host (Docker Desktop reaches `localhost` apps via `host.docker.internal`; on Linux the app must listen on `0.0.0.0`).
- `./stack hosts -Remove` takes the entries out of the hosts file again.
- macOS treats `.local` as Bonjour (mDNS), so the first lookup can be slow. Windows and Linux with hosts-file entries are fine.
- With mkcert installed the certificate is trusted automatically; otherwise trust `certs/ca.crt` (done for you on Windows; Firefox needs it imported in its own settings).

## Data & backups

Data lives in named volumes (`devstack_postgres_data` …), so `./stack down` keeps it.

```bash
./stack dump postgres          # -> backups/postgres-<time>.sql.gz  (also: mysql, mongo)
./stack reset mysql            # wipe one service
./stack nuke                   # wipe everything
```

## Notes

- S3: point any S3 SDK at MinIO `http://localhost:9000` or RustFS `http://localhost:9010` with path-style addressing. Official MinIO images stopped being published in 2025, so this uses the community build `pgsty/minio`.
- PgBouncer runs in `transaction` mode: session state (`SET search_path`, prepared statements without protocol support, advisory locks) does not persist across transactions. Use `SET LOCAL` inside a transaction, or connect to Postgres directly on 5432 for migrations.
- Postgres runs with `wal_level=logical`, so CDC tools (e.g. Debezium) work out of the box.
- MySQL has `performance_schema` off to save RAM; enable it in `config/mysql/my.cnf` when profiling.
- Postgres 18+ keeps its data in a different path; update the volume in `compose.yaml` before bumping the image.
