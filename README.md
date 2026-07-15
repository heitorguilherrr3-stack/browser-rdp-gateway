# guac-rdp

Browser-based RDP to a home Windows PC. Open a URL anywhere, sign in, get your desktop
in the tab. No VPN client, no port forwarding, nothing installed on the machine you're
sitting at.

Windows 11 + Docker Desktop. Free — no domain required.

---

## Why

The goal was: reach a home PC from a locked-down work machine using **only a browser**.

A VPN doesn't solve this. A VPN gives you a *network connection* — you'd still need an
RDP client on the far end, plus VPN software installed. That's exactly what you can't do
on a corporate device.

This is a **web gateway** instead. Apache Guacamole renders RDP as HTML5, so the remote
machine only ever loads a web page. Tailscale Funnel publishes it at a real HTTPS
hostname with no inbound ports opened.

```
[Home PC] Docker: Guacamole + guacd + Postgres    renders RDP as HTML5
    |  RDP -> host.docker.internal:3389
[Home PC] Tailscale Funnel                         public https URL, outbound only
    |
[Any browser, anywhere] -> https://<host>.tailXXXX.ts.net/guacamole
```

Verified working through a corporate VPN.

## Repo contents

| File | Purpose |
|---|---|
| **[SETUP.md](SETUP.md)** | **Start here.** Full build guide + troubleshooting. |
| [CONFIG-REFERENCE.md](CONFIG-REFERENCE.md) | Where every setting lives; which password is which |
| `docker-compose.yml` | Guacamole + guacd + Postgres |
| `start-guac.bat` / `stop-guac.bat` | Start/stop the stack (starts Docker if needed) |
| `setup-funnel.bat` / `stop-funnel.bat` | Expose publicly / take offline |
| `docker-compose.override.yml.example` | Pattern for keeping real credentials untracked |

## Quick start

```powershell
# 1. Install Docker Desktop. If it says "WSL not installed":
wsl --install          # in an Administrator PowerShell, then reboot

# 2. Clone to C:\guac-rdp, then set the Postgres password in docker-compose.yml
#    (appears twice, both must match)

# 3. Generate the DB schema
New-Item -ItemType Directory -Force -Path .\initdb | Out-Null
docker run --rm guacamole/guacamole:1.5.5 /opt/guacamole/bin/initdb.sh --postgresql `
  | Out-File -Encoding ascii .\initdb\01-schema.sql

# 4. Start
.\start-guac.bat       # -> http://localhost:8080/guacamole  (guacadmin/guacadmin)

# 5. Expose it
.\setup-funnel.bat
```

Full detail and the parts that bite in [SETUP.md](SETUP.md).

## The thing that trips everyone up

There are **three unrelated sets of credentials**:

| Credential | Lives in | For |
|---|---|---|
| Postgres user/password | `docker-compose.yml` | Containers talking to each other. **Never typed in a browser.** |
| Guacamole login | The web UI | **Your actual website login.** Starts `guacadmin`/`guacadmin`. |
| Windows RDP account | Windows | What Guacamole uses to open the RDP session |

Typing the docker-compose username into the Guacamole login page does not work. It is
not a website account.

## Known constraints

- **Windows 11 Pro required** — Home has no RDP host.
- **One interactive session** — two people connecting bump each other. Windows limit.
- **Funnel always relays** through Tailscale's servers. That's what buys you "no client
  on the far end." Expect latency; tune the display flags (SETUP.md Step 5.5).
- **Docker Desktop starts on user sign-in, not at boot** — if the PC reboots unattended,
  the stack doesn't come back and the URL 502s. Real availability gap; test it.
- **`.ts.net` may be blocked** by some corporate filters under "remote access."

## Security

This puts a login page for a remote desktop on the public internet.

- Long random password + TOTP on the Guacamole account. It is the only gate.
- If the Windows RDP account is an Administrator, compromising that login = full control
  of the PC.
- `stop-funnel.bat` when not needed.
- Using this from a work device may violate acceptable-use policy. Policy question, not
  a technical one.
- Never commit `data/` — it holds password hashes and stored RDP credentials.

## Credits

[Apache Guacamole](https://guacamole.apache.org/) (Apache-2.0) ·
[Tailscale](https://tailscale.com/) · [PostgreSQL](https://www.postgresql.org/)
