# Part 13 — Outline knowledge base with Keycloak SSO

![Every note, file and half-baked idea stays in my own attic.](hero.webp)

> Blog post: [Part 13 — How I Run My Entire Digital Life on a Raspberry Pi: Have your online notes entirely yours](https://cslev.vip/blog/raspberry-pi-self-hosting-part-13/)

## What this sets up
Outline, a self-hosted Notion alternative, with its own Postgres 15 database and local file storage on the Pi. It reuses the Redis instance from the Nextcloud stack (database `/1`, since Nextcloud uses `/0`) and logs users in through the Keycloak `pi5` realm. An NGINX server block with a dedicated, more generous rate-limit zone is included for the NGINX route.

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
1. In Keycloak, create an OpenID Connect client for Outline in the `pi5` realm with Client authentication ON, and set:
   - Root URL / Base URL: `https://<your-outline-domain>`
   - Valid redirect URIs: `https://<your-outline-domain>/*`
   - Valid post logout redirect URIs: `https://<your-keycloak-domain>/realms/pi5/protocol/openid-connect/logout?post_logout_redirect_uri=https://<your-outline-domain>`
   - Web origins: `+` or `https://<your-outline-domain>`

   Copy the client ID and secret from the Credentials tab.
2. Look up the Redis IP and password in your Nextcloud stack.
3. In the compose file, replace `<REDIS_IP>`, `outline.yourdomain.tld` and `sso.yourdomain.tld`.
4. Define these stack environment variables in Portainer:
   - `PGPASS`: Postgres password
   - `SECRET_KEY`: `openssl rand -hex 32`
   - `UTILS_SECRET`: `openssl rand -hex 32`
   - `REDIS_PASS`: the Nextcloud Redis password
   - `OIDC_ID`, `OIDC_CLIENT_SECRET`: from the Keycloak client
5. Deploy the stack. Migration log lines from Outline on the first start are normal.
6. Give the Outline user (`nodejs`, UID 1001) ownership of the data directory, otherwise file uploads fail:
   ```console
   $ cd /mnt/storage/docker/outline/
   $ sudo chown -R 1001:1001 data
   ```
7. Remote access:
   - Cloudflare Tunnel: add a public hostname, HTTP, `172.30.1.17:3000`.
   - NGINX: copy `outline.conf` into `conf.d`, replace `yourdomain.tld`, add the `outline` rate-limit zone below to `nginx.conf`, then reload NGINX.
8. Open your Outline domain and log in via SSO.

## Changes to earlier parts
_Already merged into the earlier part's files, each marked with a `# Part N` comment (where the change is optional, it is left commented out). The snippets below show what the post asks for._
**[Part 16](../part-16-nginx-remote-access/) `nginx.conf`**: add a dedicated rate-limit zone for Outline next to the existing `mylimit` zone. Outline is a React SPA that fires 30 to 60+ parallel requests on the first page load, which trips the shared `mylimit` zone (1 r/s, burst 30):
```nginx
limit_req_zone $binary_remote_addr zone=outline:10m rate=20r/s;
```
If you see `limiting requests, excess:` in the error log, this zone is what's missing.
