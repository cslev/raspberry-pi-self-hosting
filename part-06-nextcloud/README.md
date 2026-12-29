# Part 6 — Nextcloud with MariaDB and Redis

![My own cloud, tethered to my own chimney.](hero.webp)

> Blog post: [Part 6 — How I Run My Entire Digital Life on a Raspberry Pi: Breaking Free from Big Cloud and Self-Hosting Nextcloud for Total Privacy and Control](https://cslev.vip/blog/raspberry-pi-self-hosting-part-6/)

## What this sets up
A private Nextcloud instance backed by MariaDB and Redis (Redis handles both caching and file locking). Apache is capped at 20 prefork workers and the container at 3 GB RAM with no swap, after the Photos app once took the whole Pi down. Background jobs run every 5 minutes from root's crontab. Remote access is via the Cloudflare tunnel or the optional NGINX server block.

## Files
| File | Goes to (on the Pi) | Notes |
|---|---|---|
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack (or any dir with `docker compose`) | Needs the env vars listed below |
| [`mpm_prefork.conf`](mpm_prefork.conf) | `/mnt/storage/cloud/nextcloud_data/mpm_prefork.conf` | Must exist as a **file** before the first start |
| [`nginx/conf.d/nextcloud.conf`](nginx/conf.d/nextcloud.conf) | Part 16's `conf.d` directory | Only if you use NGINX instead of the tunnel. Includes Part 16's `bot-defense.inc` (copy it and the two maps in its `nginx.conf` too), but never `bot-defense-php.inc`, because Nextcloud serves `.php` URLs. |
| [`host/crontab.snippet`](host/crontab.snippet) | root's crontab | Runs `cron.php` every 5 minutes |

## Prerequisites
- [Part 1](../part-01-hardware-encrypted-storage/): encrypted storage mounted at `/mnt/storage`.
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network` (172.30.1.0/24).
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at 172.30.1.3 (used as `dns:`).
- [Part 4](../part-04-cloudflare-tunnel-ssh/): Cloudflare tunnel (`cloudflared` at 172.30.1.254), or
- [Part 16](../part-16-nginx-remote-access/): NGINX remote access (NGINX at 172.30.1.251). `TRUSTED_PROXIES` lists both IPs, so either works; change them if your containers use different ones.

## Configure
1. Copy `mpm_prefork.conf` to `/mnt/storage/cloud/nextcloud_data/mpm_prefork.conf` **before** deploying. If the path is missing, Docker creates a directory there and Apache won't start.
2. Replace `cloud.yourdomain.tld` in `OVERWRITEHOST` with your domain.
3. Define these env vars (Portainer stack variables, or a `.env` next to the compose file): `MYSQL_ROOT_PASSWORD`, `MYSQL_PASSWORD`, `REDIS_PASSWORD`, `NEXTCLOUD_ADMIN_USER`, `NEXTCLOUD_ADMIN_PASSWORD`.
4. Deploy: `docker compose up -d` (or deploy the stack in Portainer). Nextcloud only starts once `db` and `redis` pass their healthchecks; `docker ps` shows them as `healthy`.
   - Upgrading an existing install from an older MariaDB image? Back up `/mnt/storage/cloud/nextcloud_data/db` first. `MARIADB_AUTO_UPGRADE=1` upgrades the data files in place on the first start, and that can't be undone without the backup.
5. Check the caps took effect: `docker exec nextcloud apache2ctl -M | grep mpm` shows `mpm_prefork_module`, and `docker stats --no-stream nextcloud` shows a `3GiB` limit.
6. Add a published application route for `http://172.30.1.10:80` in the Cloudflare tunnel (tunnel → **Routes** → **Add route**), or drop `nginx/conf.d/nextcloud.conf` into Part 16's `conf.d` (replace `cloud.yourdomain.tld`) and reload NGINX.
7. Switch Nextcloud to cron mode and install the crontab line as root:
   ```console
   # docker exec --user www-data nextcloud php occ background:cron
   # crontab -l > /root/crontab.bak
   # { grep -v 'cron.php' /root/crontab.bak; echo '*/5 * * * * flock -n /run/nextcloud-cron.lock docker exec --user www-data nextcloud php -f /var/www/html/cron.php 2>&1 | logger -t nextcloud-cron'; } | crontab -
   ```
   Make sure the `pi` user's crontab has no `cron.php` line.
8. One-off `occ` settings from the post, as needed:
   - `config:system:set maintenance_window_start --type=integer --value=18` (integer hour in UTC; the window is 4 hours long)
   - `config:system:set overwrite.cli.url --value="https://cloud.yourdomain.tld"`
   - `config:system:set default_phone_region --value="SG"`
   - `maintenance:repair --include-expensive`, `db:add-missing-indices` when the setup checks ask for them
   - `config:system:set allow_local_remote_servers --type=boolean --value=true` only if an OIDC provider on the same LAN ([Part 12](../part-12-keycloak/)) fails at the token endpoint
9. Thumbnails: install Preview Generator (`occ app:install previewgenerator`), set the sizes before the first run (`preview_max_x`/`preview_max_y` 2048, `squareSizes` "64 256", `widthSizes` "256 1024", `heightSizes` "256"), then run once:
   `docker exec -u www-data nextcloud nice -n 19 php occ preview:generate-all -vvv`.
   After that, the app's built-in background job (driven by `cron.php`) handles new files.

Run all `occ` commands as `docker exec --user www-data nextcloud php occ ...`.

On the Cloudflare tunnel, desktop client uploads of big files fail with `413 Payload Too Large`: the free plan refuses any request over 100 MB, and the client's largest chunk is about 105 MB by default. Add `maxChunkSize=50000000` under `[General]` in `~/.config/Nextcloud/nextcloud.cfg` and restart the client.

Upgrading from an older MariaDB image (e.g. `11.4` or `11.8`): back up `/mnt/storage/cloud/nextcloud_data/db` first, either set `MARIADB_AUTO_UPGRADE=1` for the first start or run `mariadb-upgrade` in the container afterwards, enable maintenance mode, run `docker compose up -d db`, then disable maintenance mode. `docker compose restart` does not pick up compose changes.
