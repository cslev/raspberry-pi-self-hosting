# Part 5 — Vaultwarden password manager

![Your passwords, locked up in your own shop, not someone else's.](hero.webp)

> Blog post: [Part 5 — How I Run My Entire Digital Life on a Raspberry Pi: Password management with Bitwarden](https://cslev.vip/blog/raspberry-pi-self-hosting-part-5/)

## What this sets up
Vaultwarden, a lightweight Bitwarden-compatible server, at `172.30.1.6` on `pi_docker_network` with its data on the encrypted SSD. It is published through the Cloudflare Tunnel from Part 4. An NGINX server block with per-endpoint rate limits is included for the NGINX path from Part 16. Official Bitwarden apps and browser extensions connect to it as a self-hosted server.

## Files
| File | Goes to | Notes |
|------|---------|-------|
| [docker-compose.yml](docker-compose.yml) | Portainer stack `vaultwarden` | Data in `/mnt/storage/docker/vaultwarden`. |
| [nginx/conf.d/vaultwarden.conf](nginx/conf.d/vaultwarden.conf) | NGINX `conf.d` directory from [Part 16](../part-16-nginx-remote-access/) (`/etc/nginx/conf.d/` in the container) | Only for the NGINX path. Replace `yourdomain.tld`. Includes Part 16's `bot-defense.inc` and `bot-defense-php.inc` (copy them and the two maps in its `nginx.conf` too). |
| [nginx/nginx.conf.snippet](nginx/nginx.conf.snippet) | `http { }` block of the Part 16 `nginx.conf` | Defines the `vaultwarden` and `vaultwarden_icons` rate-limit zones. |

## Prerequisites
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`.
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at `172.30.1.3`, used as the container's DNS server.
- One of:
  - [Part 4](../part-04-cloudflare-tunnel-ssh/): the Cloudflare Tunnel, or
  - [Part 16](../part-16-nginx-remote-access/): NGINX, which provides `ssl.conf`, `proxy.conf` and the `mylimit` rate-limit zone used by `vaultwarden.conf`.

## Configure
1. Set `DOMAIN` to your Vaultwarden URL in `docker-compose.yml`, and set `SIGNUPS_ALLOWED=true` for now. In Portainer, create a stack named `vaultwarden` with it and deploy it (or run `docker compose up -d` from the file's directory).
2. Check that it answers on port 80 from the Pi: `telnet 172.30.1.6 80`. No ports are published on the host.
3. Expose it, using one of the two options:
   - Cloudflare Tunnel: add a published application route (e.g. `vaultwarden.<your domain>`), service type **HTTP**, URL `172.30.1.6:80`. Do not add Access policies; they break Bitwarden clients.
   - NGINX: copy `vaultwarden.conf` into the `conf.d` directory, add the two `limit_req_zone` lines from `nginx.conf.snippet` to `nginx.conf`, and reload NGINX.
4. Open the domain in a browser and create your account with a strong master password. You can import an export from Bitwarden cloud here.
5. Set `SIGNUPS_ALLOWED=false` and `INVITATIONS_ALLOWED=false`, then update the stack. Otherwise anyone who finds the address can register an account on your server. Without `INVITATIONS_ALLOWED=false` (and with no SMTP), the web vault still shows the sign-up form for organization invitees, but refuses everyone else. The admin panel (`/admin`) stays off unless you set `ADMIN_TOKEN`.
6. In the Bitwarden app, switch the server from *bitwarden.com* to **self-hosted** and enter your domain.

## Changes to earlier parts
_Already merged into the earlier part's files, each marked with a `# Part N` comment (where the change is optional, it is left commented out). The snippets below show what the post asks for._
- Part 4 (Cloudflare Tunnel): a new public hostname for Vaultwarden is added in the Cloudflare dashboard, as described in step 3. No file changes.
- Part 16 (NGINX, a later part): `nginx/nginx.conf.snippet` must go into Part 16's `nginx.conf`, inside the `http { }` block, next to the existing `mylimit` zone.
