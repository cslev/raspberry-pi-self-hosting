# Part 12 — Keycloak single sign-on

![One wristband at the booth, and every ride opens.](hero.webp)

> Blog post: [Part 12 — How I Run My Entire Digital Life on a Raspberry Pi: Unify and Elevate your Authentication with Keycloak](https://cslev.vip/blog/raspberry-pi-self-hosting-part-12/)

## What this sets up
Keycloak (pinned to 26.0.7) as the identity provider for the whole stack, using its built-in H2 database. A single `pi5` realm holds your users, and Grafana and Portainer are registered as OpenID Connect clients so you log in to both with the same Keycloak account. An optional NGINX server block puts the brute-force-prone `/realms/` endpoints behind a rate limit.

## Files
| File | Goes to (on the Pi) | Notes |
| --- | --- | --- |
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack `keycloak` | Final production state (bootstrap admin removed, volume on, `command: start`) |
| [`nginx/conf.d/keycloak.conf`](nginx/conf.d/keycloak.conf) | `/mnt/storage/docker/nginx/config/nginx/conf.d/keycloak.conf` | Only if you use the NGINX reverse proxy from Part 16. Includes Part 16's `bot-defense.inc` and `bot-defense-php.inc` (copy them and the two maps in its `nginx.conf` too). |

## Prerequisites
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`.
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at `172.30.1.3` (used as the container's DNS).
- [Part 4](../part-04-cloudflare-tunnel-ssh/): Cloudflare Tunnel for remote access, or [Part 16](../part-16-nginx-remote-access/) if you use NGINX instead (`ssl.conf`, `proxy.conf` and the `mylimit` zone come from there).
- [Part 10](../part-10-monitoring-grafana-prometheus/): Grafana, the first client wired to Keycloak.

## Configure
1. Replace `sso.yourdomain.tld` in the compose file (keep the `https://` prefix).
2. **First deploy** (bootstrap): in the compose file, uncomment `KC_BOOTSTRAP_ADMIN_USERNAME` / `KC_BOOTSTRAP_ADMIN_PASSWORD`, comment out the `volumes:` block and set `command: start-dev`. Deploy the stack. Keycloak cannot initialise into an empty mounted directory, so it must create its H2 files first.
3. Copy the H2 database out and make it writable:
   ```console
   $ mkdir -p /mnt/storage/docker/keycloak && cd /mnt/storage/docker/keycloak
   $ sudo docker cp keycloak:/opt/keycloak/data/h2 ./
   $ sudo chmod 775 -R h2/
   ```
4. Uncomment the volume lines and update the stack.
5. Add a public hostname in the Cloudflare tunnel pointing to `http://172.30.1.30:8080` (or drop `keycloak.conf` into NGINX's `conf.d` and reload).
6. In the admin console: create the `pi5` realm and a user in it (set a non-temporary password).
7. Switch to production: in the **master** realm create a permanent `admin` user and give it the `admin` and/or `realm-admin` roles from the `realm-management` client. Delete the bootstrap account, comment the two `KC_BOOTSTRAP_ADMIN_*` lines out again, set `command: start` and redeploy. You now have the file exactly as it is in this repo.
8. Test the realm user at `https://sso.yourdomain.tld/admin/pi5/console/`.
9. Register Grafana as a client (OpenID Connect, Client authentication ON, Standard flow ON, valid redirect URI `https://grafana.yourdomain.tld/login/generic_oauth`, with an underscore). Copy the client secret and add the Grafana env vars below.
10. Register Portainer as a client (Client authentication ON, only Standard flow, redirect URI `https://portainer.yourdomain.tld/*`). In Portainer go to **Settings > Authentication > OAuth > Custom** and set:
    - Authorization URL: `https://sso.yourdomain.tld/realms/pi5/protocol/openid-connect/auth`
    - Access Token URL: `https://sso.yourdomain.tld/realms/pi5/protocol/openid-connect/token`
    - Resource URL: `https://sso.yourdomain.tld/realms/pi5/protocol/openid-connect/userinfo`
    - Redirect URL: `https://portainer.yourdomain.tld`
    - Logout URL: `https://sso.yourdomain.tld/realms/pi5/protocol/openid-connect/logout?client_id=portainer&post_logout_redirect_uri=https%3A%2F%2Fportainer.yourdomain.tld`
    - User Identifier: `email`, Scopes: `openid` (optionally `profile email`)
    - Enable **Automatic user provisioning**. After the first OAuth login, log in with internal auth as admin and promote the new user to administrator.

### NGINX instead of Cloudflare Tunnel
Behind NGINX, the post says only these variables are needed (the proxy-related ones are obsolete):
```yaml
environment:
  KC_HEALTH_ENABLED: true
  KC_HTTP_ENABLED: true
  KC_HOSTNAME: https://sso.yourdomain.tld
  KC_HOSTNAME_ADMIN: https://sso.yourdomain.tld
```
In `keycloak.conf`, replace `yourdomain.tld` in the `Content-Security-Policy` headers with your own domain.

## Changes to earlier parts
_Already merged into the earlier part's files, each marked with a `# Part N` comment (where the change is optional, it is left commented out). The snippets below show what the post asks for._
**[Part 10](../part-10-monitoring-grafana-prometheus/) Grafana**: uncomment these in the Grafana service's `environment:` list and replace `your-username` with your Keycloak username (it becomes Grafana admin, everyone else a viewer). Add `GF_AUTH_DISABLE_LOGIN_FORM=true` last, once the Keycloak login works:
```yaml
#keycloak based auth
- GF_AUTH_GENERIC_OAUTH_ENABLED=true
- GF_AUTH_GENERIC_OAUTH_NAME=Keycloak
- GF_AUTH_GENERIC_OAUTH_CLIENT_ID=grafana
- GF_AUTH_GENERIC_OAUTH_CLIENT_SECRET=<paste-your-secret-here>
- GF_AUTH_GENERIC_OAUTH_AUTH_URL=https://sso.yourdomain.tld/realms/pi5/protocol/openid-connect/auth
- GF_AUTH_GENERIC_OAUTH_TOKEN_URL=https://sso.yourdomain.tld/realms/pi5/protocol/openid-connect/token
- GF_AUTH_GENERIC_OAUTH_API_URL=https://sso.yourdomain.tld/realms/pi5/protocol/openid-connect/userinfo
- GF_AUTH_GENERIC_OAUTH_SCOPES=openid profile email offline_access
- GF_AUTH_GENERIC_OAUTH_USE_REFRESH_TOKEN=true
- GF_AUTH_GENERIC_OAUTH_ALLOW_SIGN_UP=true
- GF_AUTH_GENERIC_OAUTH_ROLE_ATTRIBUTE_PATH=preferred_username == 'your-username' && 'Admin' || 'Viewer'
- GF_AUTH_SIGNOUT_REDIRECT_URL=https://grafana.yourdomain.tld
- GF_AUTH_DISABLE_LOGIN_FORM=true
```

**[Part 2](../part-02-docker-portainer/) Portainer**: no file changes; OAuth is configured in the Portainer UI (step 10). Portainer also needs a public hostname in the Cloudflare tunnel.
