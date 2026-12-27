# Part 18 — Ferdium messenger hub with a self-hosted sync server

![One window for every chat, and nobody nudging me toward Pro.](hero.webp)

> Blog post: [Part 18 — How I Run My Entire Digital Life on a Raspberry Pi: A Self-Hosted Messenger Hub That Refuses to Sell You Out](https://cslev.vip/blog/raspberry-pi-self-hosting-part-18/)

## What this sets up
The optional Ferdium sync server (`ferdium/ferdium-server`), so the Ferdium desktop app syncs its accounts, services and workspaces through your Pi instead of `api.ferdium.org`. It runs on SQLite with a static IP on `pi_docker_network`, never contacts the Franz recipe library (`CONNECT_WITH_FRANZ: "false"`), and sits behind the nginx reverse proxy from Part 16 with TLS and rate limiting. Chat content never passes through this server; it only stores configuration.

## Files
| File | Goes to (on the Pi) | Notes |
| --- | --- | --- |
| [`docker-compose.yml`](docker-compose.yml) | your Ferdium stack dir (the post doesn't name one) | Data and recipes are bind-mounted from `/mnt/storage/docker/ferdium-server/`. Registration is shown in its final state, `"false"`; see Configure. |
| [`nginx/conf.d/ferdium.conf`](nginx/conf.d/ferdium.conf) | nginx `conf.d` from Part 16 (`/mnt/storage/docker/nginx/config/nginx/conf.d/`) | The post appends this block to the Part 16 subdomains config. A separate `.conf` file works too, since `nginx.conf` includes `conf.d/*.conf`. Includes Part 16's `bot-defense.inc` and `bot-defense-php.inc` (copy them and the two maps in its `nginx.conf` too). |

## Prerequisites
- [Part 1](../part-01-hardware-encrypted-storage/): the LUKS-encrypted SSD, which holds `/mnt/storage/docker/ferdium-server/`. The server stores password hashes and JWT signing keys there.
- [Part 2](../part-02-docker-portainer/): Docker and the external `pi_docker_network`.
- [Part 16](../part-16-nginx-remote-access/): nginx with `/etc/nginx/ssl.conf`, `/etc/nginx/proxy.conf`, the `mylimit` rate-limit zone and `robots.txt`.
- The Ferdium desktop app on your computers.

## Configure
1. Create the data dirs: `mkdir -p /mnt/storage/docker/ferdium-server/{data,recipes}`.
2. In `docker-compose.yml`, replace `ferdium.yourdomain.tld` in `APP_URL`. Either fill in the SMTP block (`SMTP_HOST`, `MAIL_USERNAME`, `MAIL_PASSWORD`, `MAIL_SENDER`) or skip password-reset mail.
3. For the first run only, set `IS_REGISTRATION_ENABLED: "true"`. Then run `docker compose up -d` from the stack dir and check `docker logs -f ferdium-server` for the server listening on port 3333.
4. In `nginx/conf.d/ferdium.conf`, replace `ferdium.yourdomain.tld` and copy the file into nginx's `conf.d`. Add a CNAME `ferdium` that points at your DDNS host, then run `nginx -t && nginx -s reload`. Check it with `curl -sI https://ferdium.yourdomain.tld/health`, which should return `HTTP/2 200`. A 502 usually means the IP in the compose file and the IP in nginx don't match.
5. Register from the desktop app, not the browser, because the web dashboard has no sign-up page. On the welcome screen, click the gear icon and change the server to `https://ferdium.yourdomain.tld`, then click "Create a free account". To confirm the account exists:
   `docker exec ferdium-server sqlite3 /data/ferdium.sqlite "SELECT id, email, username, created_at FROM users;"`
6. Close registration straight away: set `IS_REGISTRATION_ENABLED: "false"` again (as in this file) and run `docker compose up -d`.
7. Back up `/mnt/storage/docker/ferdium-server/data`, which holds `ferdium.sqlite` and the `*.pem` JWT keys. The post runs a nightly `sqlite3 ferdium.sqlite ".backup '/backups/ferdium-$(date +%F).sqlite'"` in a cron container, then Nextcloud ([Part 6](../part-06-nextcloud/)) syncs the backups off the Pi.

Optional: uncomment `ssl_verify_client optional;` to use the mTLS hook from Part 16. Ferdium's desktop app can't present a client certificate on its own, though.
