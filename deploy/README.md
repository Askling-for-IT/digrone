# Production deployment

GitHub Actions publishes two GHCR images; deployment is a manual
`/opt/digrone/deploy.sh <commit-sha>` on the production VPS.
No SSH credentials are stored in GitHub.

## Shared services and routing

- Production site: **https://digröne.se**, configured as
  **https://xn--digrne-zxa.se** (the same hostname in ASCII).
- The existing shared Caddy proxy owns ports 80/443 and HTTPS certificates. It forwards the
  new hostname to `digrone-frontend:80`.
- Digröne's frontend serves static files and forwards `/api/*` and `/auth/*` to
  `digrone-backend:8080`, preserving both prefixes. SPA routes use `index.html`.
- Both services join the existing Docker network configured by `SHARED_NETWORK`.
  Names are prefixed to avoid colliding with other applications' DNS names.
- PostgreSQL is the existing `postgres:5432`, with a separate `digrone` database
  and login. No PostgreSQL server or storage volume is created by this stack.
- Keycloak uses the existing public URL configured by `KEYCLOAK_PUBLIC_URL`, with
  a separate `digrone` realm/client. No new Keycloak instance is created.

Set `SHARED_NETWORK` in `.env` to the network used by the existing proxy and
PostgreSQL containers.

## Image publishing

Pushes to `main` and manual runs of **Publish Images** publish:

- `ghcr.io/askling-for-it/digrone-backend:<commit-sha>` and `:main`
- `ghcr.io/askling-for-it/digrone-frontend:<commit-sha>` and `:main`

The namespace comes from the GitHub repository owner (`Askling-for-IT` in this
checkout). If the repository moves, update `deploy.sh` to match its new owner.
Publishing uses `GITHUB_TOKEN` with `packages: write`; no application secrets or
frontend build secrets are needed. Images target Linux amd64. The old GitHub Pages and npm deployment workflows have been removed.
The separate CI workflow checks Go vet/build and frontend TypeScript/build on
pull requests and pushes to `main`.

## First-time setup

### 1. Copy deployment files

From the checkout, replacing the SSH target:

```sh
rsync -av --exclude '.env' --exclude '.env.*' \
  deploy/ deploy@YOUR_VPS_HOST:/opt/digrone/
scp deploy/.env.example deploy@YOUR_VPS_HOST:/opt/digrone/.env.example
scp backend/imports/historical_2025_26.sql \
  deploy@YOUR_VPS_HOST:/opt/digrone/historical_2025_26.sql
```

On the server:

```sh
cd /opt/digrone
cp .env.example .env
chmod 600 .env
chmod 700 deploy.sh
docker network ls
```

Fill in `.env` with the database URL and the new realm's confidential client
secret. The database hostname is `postgres`, not `localhost`. URL-encode password
characters such as `@`, `:`, and `/` in `DATABASE_URL`. Keep the file on the VPS;
it is ignored by Git and Docker builds.

### 2. Create the application database

Use `docker ps` to identify the existing PostgreSQL and Caddy containers. In your
server shell, set these values to the actual names and deployment directory:

```sh
POSTGRES_CONTAINER=your-postgres-container
PROXY_CONTAINER=your-caddy-container
SHARED_DEPLOY_DIR=/opt/your-existing-stack
```

The existing PostgreSQL initialization scripts will not run again on an already
initialized server. Create the role/database once using its existing container:

```sh
docker exec -it "$POSTGRES_CONTAINER" sh -c 'psql -U "$POSTGRES_USER" -d postgres'
```

In the interactive psql session:

```sql
CREATE ROLE digrone LOGIN;
\password digrone
CREATE DATABASE digrone OWNER digrone;
\q
```

The password prompt avoids putting the password in shell history. Use this
password in digröne's `DATABASE_URL`, leaving other applications' databases and
credentials alone. Back up an existing digrone database before deploying
migrations to it.

### 3. Configure the production Keycloak realm

Create realm `digrone` on the existing instance and follow the
[backend Keycloak setup](../backend/README.md#keycloak-setup). Use:

| Setting | Production value |
| --- | --- |
| Client ID | `digrone` |
| Client authentication | On (confidential client) |
| Standard flow | On |
| Valid redirect URI | `https://xn--digrne-zxa.se/auth/callback` |
| Web origin | `https://xn--digrne-zxa.se` |

Copy its secret to `/opt/digrone/.env`. Keep public registration disabled in the
realm: every logged-in account can edit. No client role or role mapper is needed.
The issuer must be
`KEYCLOAK_PUBLIC_URL` followed by `/realms/digrone`, matching its discovery document and
token issuer. The backend uses this public HTTPS URL for discovery, token
exchange, and signing keys, so it must be reachable from the container.
Configure the realm before starting the backend: discovery is required even
while the public site is read-only.

### 4. Deploy images and import history

Wait for **Publish Images** to finish for the intended commit. The deployment
user's existing GHCR login can be reused if it has access to the new packages;
otherwise log in with a PAT with `read:packages`. Public packages
can be pulled without authentication.

```sh
/opt/digrone/deploy.sh <commit-sha>
```

The backend applies its embedded migrations on startup. Check logs for migration
completion and `api listening`:

```sh
docker logs digrone-digrone-backend-1
```

Once migrations through `000005` have succeeded, load history once:

```sh
docker exec -i "$POSTGRES_CONTAINER" \
  psql -X -v ON_ERROR_STOP=1 -U digrone -d digrone \
  < /opt/digrone/historical_2025_26.sql
```

This uses the existing PostgreSQL container's local socket authentication. If
your server requires a password there, use your existing psql credentials method.
Review the [historical import notes](../backend/imports/README.md) beforehand.
The import is separate from deployment and is not rerun on normal releases.

### 5. Add the hostname to the existing Caddy

Point the DNS A record for `xn--digrne-zxa.se` to the production VPS IPv4 address.
Ports 80 and 443 remain owned by the existing shared proxy container.

`shared-proxy.Caddyfile` is a template that preserves the existing application
and Keycloak routes and adds the new hostname. Compare it with the deployed
Caddyfile and retain any custom routes before using it. Place it on the VPS and
apply the supplied one-line bind-mount patch:

```sh
cp "$SHARED_DEPLOY_DIR/docker-compose.yml" "$SHARED_DEPLOY_DIR/docker-compose.yml.before-digrone"
cp /opt/digrone/shared-proxy.Caddyfile "$SHARED_DEPLOY_DIR/Caddyfile"
patch "$SHARED_DEPLOY_DIR/docker-compose.yml" < /opt/digrone/shared-proxy-compose.patch
```

The patch adds `./Caddyfile:/etc/caddy/Caddyfile:ro` to the existing frontend's
volumes; its certificate and configuration volumes are retained. Keep that mount
in the shared deployment source too, so future file copies preserve the setup.
Re-run its deployment script with the **currently deployed commit SHA** to
activate the mount, using the actual SHA in place of the placeholder:

```sh
"$SHARED_DEPLOY_DIR/deploy.sh" <current-shared-stack-commit-sha>
```

The Caddyfile is then read from the host on future shared-stack deployments. Subsequent
Caddyfile edits can be applied without recreating the container:

```sh
docker exec "$PROXY_CONTAINER" caddy reload --config /etc/caddy/Caddyfile --adapter caddyfile
```

Caddy obtains the new site's HTTPS certificate. Verify both domains after the
proxy change; the existing application keeps its API and Keycloak routes.

## Later releases and verification

After the image workflow succeeds:

```sh
/opt/digrone/deploy.sh <commit-sha>
curl --fail https://xn--digrne-zxa.se/health
curl --fail https://xn--digrne-zxa.se/db-health
curl --fail https://xn--digrne-zxa.se/version
curl --fail https://xn--digrne-zxa.se/api/statistics/players
```

Check the homepage, `/statistics`, and redirects from the former cup URLs. At
`/admin`, verify login, match/event saves, and logout. All logged-in realm users
can edit without a client role. No new migration is required for that policy;
existing role mappings may remain but are ignored. Imported historical matches
are read-only in the UI.

The script pulls both images before updating either container. It only manages
the `digrone` Compose project; PostgreSQL, Keycloak, and the shared edge remain in
the shared infrastructure project. The script prunes dangling images afterward.

Deploy an older SHA to roll back the application images. This does **not** roll
back database migrations; assess schema compatibility before reverting an image.
Stopping/recreating the shared infrastructure project can interrupt digröne too.
Stop digröne first if deliberately removing/recreating that Docker network, and
restart it after the shared services are available.

## Local verification

Both production images were built locally. An isolated Docker check used a
disposable PostgreSQL database, mock OIDC discovery, and both Caddy proxy layers.
It verified startup migrations through `000005`, public reads, admin protection
for writes, the production callback URL and Secure login cookie, SPA fallback,
and preservation of the existing API/Keycloak paths. The temporary containers,
database, network, and fixtures were removed. Real production Keycloak login,
DNS, and public certificate issuance still need verification on the VPS.

References: [Docker shared Compose networking](https://docs.docker.com/compose/how-tos/networking/)
and [Caddy path handling](https://caddyserver.com/docs/caddyfile/directives/handle).
