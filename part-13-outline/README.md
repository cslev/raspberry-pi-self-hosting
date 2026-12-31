# Part 13 — Outline knowledge base with Keycloak SSO

![Every note, file and half-baked idea stays in my own attic.](hero.webp)

> Blog post: [Part 13 — How I Run My Entire Digital Life on a Raspberry Pi: Have your online notes entirely yours](https://cslev.vip/blog/raspberry-pi-self-hosting-part-13/)

## What this sets up
Outline, a self-hosted Notion alternative, with its own Postgres 18 database and local file storage on the Pi. It reuses the Redis instance from the Nextcloud stack (database `/1`, since Nextcloud uses `/0`) and logs users in through the Keycloak `pi5` realm. An NGINX server block with a dedicated, more generous rate-limit zone is included for the NGINX route.

## Files
| File | Goes to (on the Pi) | Notes |
| --- | --- | --- |
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack `outline` | Data under `/mnt/storage/docker/outline/` |
| [`nginx/conf.d/outline.conf`](nginx/conf.d/outline.conf) | `/mnt/storage/docker/nginx/config/nginx/conf.d/outline.conf` | Only if you use the NGINX reverse proxy from Part 16. Includes Part 16's `bot-defense.inc` and `bot-defense-php.inc` (copy them and the two maps in its `nginx.conf` too). |

## Prerequisites
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`.
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at `172.30.1.3`.
- [Part 6](../part-06-nextcloud/): the Nextcloud stack's Redis container (its IP and password).
- [Part 12](../part-12-keycloak/): Keycloak with the `pi5` realm.
- [Part 4](../part-04-cloudflare-tunnel-ssh/) (Cloudflare Tunnel) or [Part 16](../part-16-nginx-remote-access/) (NGINX) for remote access.

## Configure
1. In Keycloak, create an OpenID Connect client called `outline` in the `pi5` realm with Client authentication ON and only Standard flow, and set:
   - Root URL / Home URL: `https://outline.yourdomain.tld`
   - Valid redirect URIs: `https://outline.yourdomain.tld/auth/oidc.callback`
   - Valid post logout redirect URIs: `https://outline.yourdomain.tld` (no trailing slash, otherwise logging out fails with "Invalid redirect uri")
   - Web origins: `https://outline.yourdomain.tld`

   Copy the client secret from the Credentials tab. Your user needs an email address in Keycloak.
2. Create the data folder for the Outline user (`nodejs`, UID 1001), otherwise file uploads fail:
   ```console
   $ sudo mkdir -p /mnt/storage/docker/outline/data
   $ sudo chown -R 1001:1001 /mnt/storage/docker/outline/data
   ```
3. In the compose file, replace `outline.yourdomain.tld` and `sso.yourdomain.tld`. `172.30.1.12` is Redis from Part 6.
4. Define these stack environment variables in Portainer:
   - `PGPASS`: Postgres password, `openssl rand -hex 32` (it is part of a URL, so no special characters)
   - `SECRET_KEY`: `openssl rand -hex 32` (keep a copy, you need it to restore a backup)
   - `UTILS_SECRET`: `openssl rand -hex 32`
   - `REDIS_PASS`: the Nextcloud Redis password
   - `OIDC_ID`: `outline`
   - `OIDC_CLIENT_SECRET`: from the Keycloak client
5. Deploy the stack. Migration log lines from Outline on the first start are normal.
6. Remote access:
   - Cloudflare Tunnel: add a Published application route, HTTP, `172.30.1.17:3000`.
   - NGINX: copy `outline.conf` into `conf.d`, replace `yourdomain.tld`, add the `outline` rate-limit zone below to `nginx.conf`, then reload NGINX.
7. Open your Outline domain and log in via SSO. The first user becomes the admin.

The upload limit is about 100 MB. To raise it, change `FILE_STORAGE_UPLOAD_MAX_SIZE` in the compose file and `client_max_body_size` in `outline.conf` together.

## Backup
Keep the `data` folder, the `SECRET_KEY`, and a dump of the database:
```console
$ cd /mnt/storage/docker/outline
$ sudo docker exec postgres pg_dump -U outline -Fc outline | sudo tee outline.dump > /dev/null
```

## Coming from Postgres 15?
Postgres 18 can't read the old `pgdata` folder. Don't just change the image tag; follow the [appendix of the blog post](https://cslev.vip/blog/raspberry-pi-self-hosting-part-13/#appendix-migrate-from-postgres-15-to-18) to dump and restore the database.

## Changes to earlier parts
_Already merged into the earlier part's files, each marked with a `# Part N` comment (where the change is optional, it is left commented out). The snippets below show what the post asks for._
**[Part 16](../part-16-nginx-remote-access/) `nginx.conf`**: add a dedicated rate-limit zone for Outline next to the existing `mylimit` zone. Outline is a React SPA that fires 30 to 60+ parallel requests on the first page load, which trips the shared `mylimit` zone (1 r/s, burst 30):
```nginx
limit_req_zone $binary_remote_addr zone=outline:10m rate=20r/s;
```
If you see `limiting requests, excess:` in the error log, this zone is what's missing.
