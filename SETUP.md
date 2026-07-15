# Browser-based RDP from anywhere — free stack (Guacamole + Tailscale Funnel)

Go to a URL in Chrome from any machine, log in with username/password + TOTP 2FA,
and get your home desktop in the browser. No router port forwarding. No client install
on the machine you're browsing from.

```
[Home PC] Docker: Guacamole + guacd + Postgres   (renders RDP as HTML5)
    |  RDP to this PC (or another home PC)
[Home PC] Tailscale Funnel                        (free public https URL, outbound only)
    |
[Any Chrome, anywhere] -> https://<yourpc>.tailXXXX.ts.net/guacamole
```

---

## Prerequisites (one time)

1. **Install Docker Desktop for Windows.**
   If it errors with **"WSL not installed"**, that's expected — WSL is a Windows feature
   Docker uses as its backend. It does not turn your PC into Linux. Fix it with an
   **Administrator** PowerShell:

   ```powershell
   wsl --install
   ```

   Reboot, then start Docker Desktop again. (If Docker then complains about
   virtualization / VT-x / AMD-V, enable virtualization in your BIOS.)

2. **Enable Remote Desktop on the target PC:**
   Settings > System > Remote Desktop > On.
   RDP requires **Windows 11 Pro** — Home edition has no RDP host.
3. Note the target PC's info:
   - If Guacamole runs on the SAME PC you want to RDP into, the RDP host is
     `host.docker.internal` (already set below).
   - If it's a DIFFERENT home PC, use that PC's LAN IP (e.g. 192.168.1.50).

---

## Step 1 — Put the files in place

Put `docker-compose.yml` and this file in a folder on your PC, e.g. `C:\guac-rdp\`.

Open `docker-compose.yml` and set the internal database credentials. Each value
appears **twice** and the two copies must match exactly:

- Password: replace both `CHANGE_ME_db_password` (in `POSTGRES_PASSWORD` and
  `POSTGRESQL_PASSWORD`) with the same strong password.
- Username (optional): the default is `guacamole_user`, in `POSTGRES_USER` and
  `POSTGRESQL_USER`. You can change it to anything, but change both copies.

Note: these are the internal Postgres credentials the containers use to talk to each
other — you never type them in a browser. Your actual website login (`guacadmin`) is
set later in Step 4.

## Step 2 — Generate the database schema

Open PowerShell in `C:\guac-rdp\` (type `powershell` in the Explorer address bar and press Enter).

**2a. Confirm Docker is actually running:**

```powershell
docker version
```

If you see a "Server:" section, Docker is up — continue.
If it errors about the daemon / pipe, Docker Desktop isn't running (or WSL isn't
installed yet). Start Docker Desktop first; if it complains about WSL, run
`wsl --install` in an Administrator PowerShell, reboot, then come back.

**2b. Create the initdb folder** (the schema command writes into it, so it must exist first):

```powershell
New-Item -ItemType Directory -Force -Path C:\guac-rdp\initdb | Out-Null
```

**2c. Generate the schema.** Use this exact command — the `Out-File -Encoding ascii`
part avoids a PowerShell quirk where the default `>` writes UTF-16/BOM and corrupts the SQL:

```powershell
docker run --rm guacamole/guacamole:1.5.5 /opt/guacamole/bin/initdb.sh --postgresql `
  | Out-File -Encoding ascii C:\guac-rdp\initdb\01-schema.sql
```

**2d. Verify the file has real SQL in it:**

```powershell
Get-Item C:\guac-rdp\initdb\01-schema.sql | Select-Object Length
Get-Content C:\guac-rdp\initdb\01-schema.sql -TotalCount 5
```

Expect `Length` around 25,000 (~25 KB) and the first lines to be an Apache license
comment block (`-- Licensed to the Apache Software Foundation...`).

If it's 0 bytes, or the first lines are an error message instead of SQL comments, the
docker run failed (usually Docker not running) — fix that and re-run 2c.

## Step 3 — Start the stack

**Easy way:** double-click **`start-guac.bat`**. It starts Docker Desktop if it isn't
running, waits for the daemon, brings up the containers, and opens the browser for you.
(`stop-guac.bat` shuts it down; your data is kept.)

**Manual way:**

```powershell
docker compose up -d
```

If you get `failed to connect to the docker API at npipe:...` / `The system cannot find
the file specified`, that just means **Docker Desktop isn't running**. Start it from the
Start menu, wait for the whale icon to go steady, and retry. (Or just use `start-guac.bat`,
which handles this.)

Wait ~30 seconds, then open: http://localhost:8080/guacamole

Default login: **guacadmin / guacadmin**

## Step 4 — Create your own admin account (do this in order!)

`guacadmin` is the default account baked into the schema. It is the only way in on first
boot. You will replace it with your own username.

> **Do NOT change guacadmin's password.** Leave it as `guacadmin` until you have a
> working replacement admin account. If you change it and forget it, you are locked out
> and the only clean fix is wiping the database (see Troubleshooting).

**Order matters. Follow exactly:**

1. Log in as **guacadmin / guacadmin**.
2. Settings > **Users** > **New User**.
3. Set your username (e.g. `yourname`) and a **strong password** — this is the account that
   will be exposed to the internet, so make it long and random.
4. Scroll to **PERMISSIONS** and tick:
   - **Administer system**  <- the critical one; without it you get no admin tabs
   - Create new users
   - Create new connections
   - (the other create-* boxes are fine to tick too)
5. Click **Save**.
6. **Log out. Log back in as your new user.**
7. **Verify it worked:** you must see the **Users / Groups / Connections** tabs in
   Settings. If you only see "Active Sessions" and "Preferences", the
   *Administer system* permission did not save — log back in as guacadmin, re-tick it,
   save again, and re-check.
8. Only once your account has the admin tabs: Settings > Users > **guacadmin** > **Delete**.
   (Guacamole refuses to delete the account you are currently logged in as — that is why
   you must be logged in as your new user to do this.)

### 2FA (TOTP)

Because `TOTP_ENABLED=true`, the **next login** shows a QR code. Scan it with Google
Authenticator / Authy. From then on: password + 6-digit code.

## Step 4.5 — Create a dedicated local Windows account for RDP

RDP needs a real Windows password. It will **not** accept a blank password, and a PIN /
Windows Hello is not a password. If your main login is a **Microsoft account**
(Settings > Accounts > Your info shows an email), RDP with it is fiddly.

Cleanest fix: make a dedicated **local** Windows account just for RDP.

1. Settings > Accounts > **Other users** > **Add account**.
2. Click **"I don't have this person's sign-in information."**
3. Click **"Add a user without a Microsoft account."**
4. Username: e.g. `rdpuser` (no spaces). Password: **long and random** — this account is
   internet-facing. Save it in your password manager. Fill in the security questions.
5. Add it to the Remote Desktop Users group. In an **Administrator** PowerShell:

```powershell
net localgroup "Remote Desktop Users" rdpuser /add
```

6. **Make Windows build the account's profile before you use it.** RDP into an account
   that has never logged in can fail. Easiest way, no switching required:

   ```powershell
   runas /user:rdpuser cmd.exe
   ```

   Enter that account's password. A cmd window opens running as that user — that's the
   profile being created. Close it; done.

   (If you'd rather switch users properly: `Win + L` then pick the account on the lock
   screen. Note that **Win+L and Ctrl+Alt+Del are captured by your local machine if you
   are already in an RDP session** and never reach the remote PC. From inside an RDP
   session use `tsdiscon` to drop to the remote lock screen, or **Ctrl+Alt+End** as the
   remote Ctrl+Alt+Del.)
7. Verify the group membership actually took (watch for typos — the account name must
   match exactly):

```powershell
net localgroup "Remote Desktop Users"
```

   The account should be listed.

8. Get the machine name for later (if a bare username doesn't work, you'll use
   `PCNAME\rdpuser`):

```powershell
hostname
```

**Standard vs Administrator:** the new account is created as Standard. That's safer for
an internet-facing account, but you won't be able to do admin tasks in that session
without a UAC prompt. If you need to administer the box remotely, change it:
Settings > Accounts > Other users > (account) > **Change account type** > Administrator.
Understand the tradeoff — an admin account reachable from the internet raises the stakes
on that password considerably.

Also confirm Remote Desktop is on: Settings > System > **Remote Desktop** > On.
(Requires Windows 11 **Pro**; Home has no RDP host.)

## Step 5 — Add your RDP connection

Settings > Connections > New Connection:

- **Name:** Home PC
- **Protocol:** RDP
- **Parameters > Network:**
  - Hostname: `host.docker.internal`  (same PC)  — or the other PC's LAN IP
  - Port: `3389`
- **Authentication:**
  - Username: `rdpuser` (the local account from Step 4.5).
    If login fails, try `PCNAME\rdpuser` using the name from `hostname`.
  - Password: that account's password
  - Domain: **leave blank** for a local account
- **Security:** set **Security mode = NLA** if your PC uses Network Level Authentication (default). If you get a handshake error, try `RDP` or `Any`.
- **Display:** tick **Ignore server certificate** to avoid self-signed cert prompts.

Save. Click the connection from the home screen — you should see your desktop in the
browser. Test this on the LAN first before exposing it.

### Expect the "Another user is signed in" prompt

Windows 11 allows only **one interactive session at a time**. If someone is logged in at
the console (or via another RDP session) as a different user, connecting will show
*"Another user is signed in. If you continue, they'll be disconnected."* Click **Yes** to
take over. This is normal, not an error.

This makes testing awkward when the Guacamole host and the RDP target are the same PC and
you're testing *from* an RDP session into that same PC — you'll bump yourself every time.
Test from the console if you can. Useful command to see who's logged in:

```powershell
query user
```

`Active` = live session, `Disc` = disconnected but still resident.

### Step 5.5 — Tune for speed (do this if it feels sluggish)

RDP defaults are tuned for a LAN. Over the internet — and especially through a corporate
VPN plus Tailscale's relay — you need to tell Windows to send less. Edit the connection:

- **Display > Color depth:** `16-bit` (down from 32). Biggest single win.
- **Display > Width / Height:** cap it, e.g. `1280` x `720`.
- **Enable wallpaper:** OFF
- **Enable desktop composition (Aero):** OFF
- **Enable font smoothing (ClearType):** OFF
- **Enable full window drag:** OFF
- **Enable menu animations:** OFF
- **Enable theming:** OFF (if you don't care how it looks)
- **Audio:** disable if you don't need sound — it streams constantly.

Save, disconnect, reconnect.

Realistic expectation: tuned, this is fine for terminals, files, and light desktop work.
It will never feel local, and it won't be good for video or animation. Funnel **always**
relays through Tailscale's infrastructure — that's the price of needing no client on the
remote end, and there is no direct path to optimize.

## Step 6 — Expose it publicly with Tailscale Funnel (free, no domain)

**Easy way:** double-click **`setup-funnel.bat`**. It installs Tailscale via winget if
needed, checks Guacamole is running, signs you in, opens the admin page for the one
manual toggle, then starts Funnel and prints your URL.
(`stop-funnel.bat` takes it back off the internet.)

**Manual way:**

1. Install Tailscale:

```powershell
winget install --id Tailscale.Tailscale -e
```

2. Sign in (opens a browser):

```powershell
tailscale up
```

3. **This part can't be scripted** — in the admin console at
   https://login.tailscale.com/admin/dns enable:
   - **MagicDNS**
   - **HTTPS Certificates**

   Funnel also has to be permitted by your tailnet policy. If step 4 errors, Tailscale
   prints a link — open it, approve, retry.

4. Start Funnel:

```powershell
tailscale funnel --bg 8080
```

It prints your public URL, e.g. `https://yourpc.tailXXXX.ts.net/`

Your app is at: **`https://yourpc.tailXXXX.ts.net/guacamole`**

That's the link you open in Chrome from anywhere. Guacamole's login page + TOTP is your gate.

Check status any time with `tailscale funnel status`. Turn it off with
`tailscale funnel --bg off`.

> **Once Funnel is on, your Guacamole login is exposed to the public internet.** Make sure
> the admin account has a long random password and TOTP is set up before you leave it running.

---

## Keeping it available (important)

Remote access is useless if the box isn't reachable when you're away. Three things:

1. **The PC must stay awake.**
   Settings > System > Power > Screen and sleep > "When plugged in, put my device to
   sleep" = **Never**. A laptop that sleeps kills everything.

2. **Docker Desktop must start automatically.**
   Docker Desktop > Settings > General > tick **"Start Docker Desktop when you sign in."**
   Combined with `restart: unless-stopped` in the compose file, containers come back on
   their own.

3. **The unattended-reboot gotcha.** Docker Desktop starts on *user sign-in*, not at boot.
   If the PC reboots (Windows Update, power blip) and nobody signs in at the console,
   Docker never starts, the containers never start, and your public URL returns 502 —
   with no way to fix it remotely, because fixing it requires being at the machine.

   **Test this before you rely on it:** reboot, do NOT sign in, then try the URL from
   your phone. If it 502s, your options are enabling Windows auto-login (convenient,
   but it means the machine boots straight into a logged-in desktop), or running Docker
   Engine as a service instead of Docker Desktop.

   Funnel itself is fine — `tailscale funnel --bg` runs as a service and survives reboots
   without a login.

## Daily use

Once set up, there's nothing to do — it just runs. The scripts are for when you need them:

| Script | What it does |
|---|---|
| `start-guac.bat` | Starts Docker if needed, brings up containers, opens the browser |
| `stop-guac.bat` | Shuts the stack down (data preserved in `.\data`) |
| `setup-funnel.bat` | Installs/configures Tailscale, exposes Guacamole publicly |
| `stop-funnel.bat` | Takes it back off the internet (still works on localhost) |

**From anywhere:** open your Funnel URL, log in, click the connection.
**At home:** `http://localhost:8080/guacamole` works without Funnel.

Handy commands:

```powershell
docker compose ps          # are the containers up?
docker compose logs -f guacamole   # live logs (Ctrl+C exits the view, not the container)
tailscale funnel status    # is it exposed, and at what URL?
query user                 # who's logged into Windows right now
```

## Giving someone else access

Anyone with the URL reaches your **Guacamole login page** — they do NOT need Tailscale,
an account, or any software. Access is controlled entirely by Guacamole users.

To add a person: Settings > Users > New User, give them a password, and grant them READ
on just the connection they should use. Do **not** tick *Administer system*.

**Think carefully before doing this.** A Guacamole user is a separate *login*, but if you
point two people at the same connection they land in the **same Windows account** — same
session, same files, same privileges. And if that Windows account is an Administrator,
you have handed them full control of the machine.

If you genuinely want multiple people, do it properly:
- One **Windows** account per person (Standard, not admin), each in *Remote Desktop Users*
- One **Guacamole connection** per Windows account
- One **Guacamole user** per person, with access to only their connection

Even then, Windows 11's one-interactive-session limit means two people connecting at once
will disconnect each other. It is not a multi-seat setup.

## Security notes

Read this once. You have deliberately put a login page for a remote desktop on the public
internet.

- **Your URL is public, not secret.** It's unguessable, but anyone who has it (or finds it)
  reaches your login page. Treat it as semi-public.
- **The Guacamole password + TOTP is the only thing protecting the machine.** Make the
  password long and random. Keep TOTP on. Don't reuse the password anywhere.
- **If the RDP Windows account is an Administrator**, a compromise of that Guacamole login
  is a full compromise of the PC.
- **Turn it off when you don't need it:** `stop-funnel.bat`. Local access still works.
- **Corporate devices:** using this from a work PC is a policy question, not a technical
  one. Many acceptable-use policies prohibit remote access to personal machines, and EDR
  tooling can log browser activity even when nothing is blocked. Know your employer's
  rules before relying on it.
- **Keep it patched:** `docker compose pull && docker compose up -d` occasionally. This
  stack pins Guacamole 1.5.5; check for newer releases periodically.

## Pointing at a SECOND home PC later

Just edit the connection's Hostname (Step 5) to that PC's LAN IP. Enable Remote Desktop
on that PC too. Nothing else changes.

## Optional upgrade: custom domain via Cloudflare

Swapping Tailscale Funnel for a ~$10/yr domain + **Cloudflare Tunnel** + **Cloudflare
Access** buys you three things:

1. **Passkeys / SSO as the front gate.** Guacamole's built-in login is password + TOTP
   only. Cloudflare Access puts a real auth wall (passkey, Google, GitHub, OTP) *in front*
   of Guacamole, so attackers never even reach the login page.
2. **Less likely to be blocked.** `.ts.net` sits on some corporate filter blocklists under
   "remote access." Your own `rdp.yourname.com` is indistinguishable from any other site.
3. **Possibly faster.** Cloudflare's edge network is far larger than Tailscale's relays and
   likely has a POP near both ends.

It replaces Step 6 only; Steps 1-5 stay identical.

## Why not just a VPN?

Worth recording, since it's the obvious question. A classic VPN (including plain Tailscale,
without Funnel) gives you a *network connection* — you'd still need an RDP client on the
remote machine, and Tailscale installed on it. That fails the "sign in on any browser,
install nothing" requirement, especially on a locked-down work PC. Guacamole + Funnel is a
**web gateway**, not a VPN: the remote machine only ever loads a web page.

## Troubleshooting

- **"Invalid Login" with the username you set in docker-compose:** that username is the
  *Postgres* account, not a website login. The website login is `guacadmin` (or whatever
  account you created in Step 4). They are unrelated.
- **Locked out of Guacamole / forgot the admin password:** wipe and re-init. This deletes
  all Guacamole users and connections and reloads the schema (guacadmin/guacadmin again):

```powershell
docker compose down
Remove-Item -Recurse -Force C:\guac-rdp\data
docker compose up -d
```

- **New user has no admin tabs (only Active Sessions + Preferences):** the
  **Administer system** permission didn't save. Log in as an admin, re-tick it, save.
- **Can't delete guacadmin ("Deleting your own user is not allowed"):** you're logged in
  as guacadmin. Log in as your own admin account first, then delete it.
- **Changing the DB user/password in docker-compose has no effect:** Postgres only creates
  that account on *first* init. To change it you must wipe `.\data` (see above).
- **Blank screen / immediately disconnects:** almost always the RDP Security mode. Try NLA -> RDP -> Any.
- **RDP rejects the login:** blank passwords are not allowed; a PIN is not a password. Use
  a local account with a real password (Step 4.5). Try `PCNAME\username` form.
- **"host.docker.internal" not found:** you're on an old Docker; use the PC's LAN IP instead.
- **Login QR never appears:** confirm `TOTP_ENABLED: "true"` and `docker compose restart guacamole`.
- **Funnel URL 502:** Guacamole isn't up yet, or you funneled the wrong port (must be
  `8080`), or the PC rebooted and nobody signed in so Docker never started.
- **First load of the Funnel URL hangs or errors:** the TLS cert is being provisioned on
  first request. Wait 30-60s and refresh.
- **`tailscale status` says "401 Unauthorized: Tailscale already in use by <user>":** you're
  running it as a different Windows user than the one running the Tailscale GUI. Harmless —
  it does not affect Funnel. Run it as the user who signed in to Tailscale.
- **Win+L / Ctrl+Alt+Del do nothing on the remote PC:** your local machine captures them.
  Use `tsdiscon` (drops to the remote lock screen) or **Ctrl+Alt+End**. In Guacamole, the
  on-screen keyboard can send Ctrl+Alt+Del.
- **`runas` fails with "1326: The user name or password is incorrect":** just a typo — that
  error is literal.
- **PowerShell `>` redirect produces a broken SQL file:** PowerShell writes UTF-16/BOM. Use
  `| Out-File -Encoding ascii` instead. (Already handled in Step 2c.)
- **Everything is very slow:** see Step 5.5. Funnel always relays via Tailscale's servers;
  add a corporate VPN on top and latency compounds. Tune color depth and resolution first.
