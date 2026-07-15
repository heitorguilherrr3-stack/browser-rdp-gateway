# Config reference

Where everything lives, and which password is which.

---

## The three credential sets (this trips everyone up)

### 1. Postgres — internal only

- **Lives in:** `docker-compose.yml`, as `POSTGRES_USER` / `POSTGRES_PASSWORD` and
  `POSTGRESQL_USER` / `POSTGRESQL_PASSWORD`
- **Each value appears twice and both copies must match**, or Guacamole can't reach the DB.
- **Used for:** the Guacamole container authenticating to the Postgres container. Nothing else.
- **You never type this anywhere.** It is not a website login.
- **Exposure:** none. Postgres has no `ports:` entry, so it's only reachable on Docker's
  internal `guacnet` network. Nothing outside Docker can connect to it, which is why this
  password is low-stakes.
- **Changing it later:** the account is only created on Postgres's *first* init. Editing
  the compose file afterwards does nothing — Postgres keeps the old account and Guacamole
  fails to connect. To actually change it you must wipe the DB (see below).

### 2. Guacamole — your website login

- **Lives in:** the Postgres database, managed through the web UI.
- **Starts as:** `guacadmin` / `guacadmin` (seeded by the schema).
- **This is the login you type in Chrome.** This is the one exposed to the internet.
- **Do not change guacadmin's password** — create your own account and delete guacadmin
  instead. If you change it and forget it, the only clean fix is wiping the DB.

### 3. Windows RDP account

- **Lives in:** Windows (Settings > Accounts > Other users).
- **Used by:** Guacamole, stored in the connection config, to open the RDP session.
- **Must be:** a local account with a real password. Blank passwords are rejected by RDP;
  a PIN or Windows Hello is not a password.
- **Must be in:** the `Remote Desktop Users` group (or be an Administrator).

---

## Settings map

| Setting | Where |
|---|---|
| Postgres user/password | `docker-compose.yml` (2 places each) |
| Guacamole web port (`8080`) | `docker-compose.yml` > `guacamole` > `ports` |
| TOTP 2FA on/off | `docker-compose.yml` > `TOTP_ENABLED` |
| Image versions (pinned `1.5.5`) | `docker-compose.yml` > `image:` lines |
| DB data on disk | `.\data\postgres` |
| DB schema, loaded on first init | `.\initdb\01-schema.sql` |
| Guacamole users & permissions | Web UI > Settings > Users |
| RDP connection settings | Web UI > Settings > Connections |
| Display / performance tuning | Web UI > Settings > Connections > (connection) > Display |
| Public URL on/off | `tailscale funnel --bg 8080` / `--bg off` |

---

## RDP connection settings that matter

| Field | Value | Note |
|---|---|---|
| Protocol | RDP | |
| Hostname | `host.docker.internal` | Same PC. Use the LAN IP for a different PC. |
| Port | `3389` | |
| Username | the local Windows account | Try `PCNAME\user` if bare name fails (`hostname` to get PCNAME) |
| Domain | *blank* | Blank for a local account |
| Security mode | `NLA` | If handshake fails, try `RDP`, then `Any` |
| Ignore server certificate | ticked | Avoids self-signed cert prompts |

### Performance flags (set these if it's slow)

| Field | Value |
|---|---|
| Color depth | `16-bit` — biggest single win |
| Width / Height | `1280` x `720` |
| Enable wallpaper | OFF |
| Enable desktop composition | OFF |
| Enable font smoothing | OFF |
| Enable full window drag | OFF |
| Enable menu animations | OFF |
| Enable theming | OFF |
| Audio | disable if unused |

---

## Known constraints

- **Windows 11 Pro required.** Home has no RDP host.
- **One interactive session.** Two people connecting at once bump each other. This is a
  Windows limit, not a Guacamole one. Expect the "Another user is signed in" prompt.
- **Funnel always relays** through Tailscale's infrastructure — that's what makes it
  publicly reachable with no client on the far end. There's no direct path to optimize.
  Expect latency; tune the display flags instead.
- **Docker Desktop starts on user sign-in, not at boot.** If the PC reboots unattended,
  the stack doesn't come back and the URL 502s. See SETUP.md > Keeping it available.
- **`.ts.net` may be blocked** by some corporate web filters under "remote access."
  A custom domain via Cloudflare avoids this.

---

## Emergency: locked out of Guacamole

Wipes all Guacamole users and connections, reloads the schema, resets to
`guacadmin` / `guacadmin`. Does not touch Windows or Tailscale.

```powershell
cd C:\guac-rdp
docker compose down
Remove-Item -Recurse -Force C:\guac-rdp\data
docker compose up -d
```

Wait ~30s, then log in at http://localhost:8080/guacamole and redo Step 4.

> Editing password hashes directly in Postgres is not worth attempting — Guacamole's
> hashing scheme is easy to get wrong, and `pgcrypto` isn't enabled in this image by
> default. The wipe is faster and always works.

---

## Maintenance

```powershell
# Update to latest images (check for a newer Guacamole release first)
cd C:\guac-rdp
docker compose pull
docker compose up -d

# Back up the database
docker exec guac-postgres pg_dump -U <your_pg_user> guacamole_db > backup.sql
```

Your Guacamole users, connections, and stored RDP passwords all live in `.\data\postgres`.
Back that up — or just re-run the setup, it's ~10 minutes.
