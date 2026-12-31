# Part 12 — Keycloak single sign-on

![One wristband at the booth, and every ride opens.](hero.webp)

> Blog post: [Part 12 — How I Run My Entire Digital Life on a Raspberry Pi: Unify and Elevate your Authentication with Keycloak](https://cslev.vip/blog/raspberry-pi-self-hosting-part-12/)

## What this sets up
Keycloak (pinned to 26.8.4) as the identity provider for the whole stack, using its built-in H2 database. A single `pi5` realm holds your users, and Grafana, Portainer and Nextcloud are registered as OpenID Connect clients so you log in to all of them with the same Keycloak account. An optional NGINX server block puts the brute-force-prone `/realms/` endpoints behind a rate limit.

## Files
| File | Goes to (on the Pi) | Notes |
| --- | --- | --- |
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack `keycloak` | Final state (bootstrap admin removed, volume on) |
| [`nginx/conf.d/keycloak.conf`](nginx/conf.d/keycloak.conf) | `/mnt/storage/docker/nginx/config/nginx/conf.d/keycloak.conf` | Only if you use the NGINX reverse proxy from Part 16. Includes Part 16's `bot-defense.inc` and `bot-defense-php.inc` (copy them and the two maps in its `nginx.conf` too), and relies on its `proxy.conf` to overwrite `X-Forwarded-For`. |

## Prerequisites
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`.
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at `172.30.1.3` (used as the container's DNS).
- [Part 4](../part-04-cloudflare-tunnel-ssh/): Cloudflare Tunnel for remote access, or [Part 16](../part-16-nginx-remote-access/) if you use NGINX instead (`ssl.conf`, `proxy.conf` and the `mylimit` zone come from there).
- [Part 10](../part-10-monitoring-grafana-prometheus/): Grafana, the first client wired to Keycloak.
- [Part 6](../part-06-nextcloud/): Nextcloud, only if you want to log in to it with Keycloak (step 12).

## Configure
1. Replace `sso.yourdomain.tld` in the compose file (keep the `https://` prefix).
2. **First deploy**: uncomment `KC_BOOTSTRAP_ADMIN_USERNAME` / `KC_BOOTSTRAP_ADMIN_PASSWORD` (set your own password) and comment out the `volumes:` block. Deploy the stack. Keycloak doesn't run as root, so it can't create its database in an empty directory owned by root.
3. Copy the H2 database out and make it writable:
   ```console
   $ sudo docker stop keycloak
   $ sudo mkdir -p /mnt/storage/docker/keycloak && cd /mnt/storage/docker/keycloak
   $ sudo docker cp keycloak:/opt/keycloak/data/h2 ./
   $ sudo chmod -R 775 h2/
   ```
4. Uncomment the volume lines and update the stack.
5. Add a Published application route in the Cloudflare tunnel pointing to `http://172.30.1.30:8080` (or drop `keycloak.conf` into NGINX's `conf.d`, put your domain in its `server_name` and `Content-Security-Policy` lines, and reload).
6. In the admin console: create the `pi5` realm (**Manage realms > Create realm**) and a user in it (set a non-temporary password and an email address).
7. In the **master** realm, create a permanent `admin` user, and give it the `admin` realm role (**Role mapping > Assign role > Realm roles**). Keep `default-roles-master` on it too, otherwise its own account page fails with "Something went wrong". Add **Configure OTP** to its required user actions for two-factor login. Once you can log in with it, delete the bootstrap account, comment the two `KC_BOOTSTRAP_ADMIN_*` lines out again, and redeploy. You now have the file exactly as it is in this repo.
8. In both realms, turn on **Realm settings > Security defenses > Brute force detection > Lockout temporarily**.
9. Test the realm user at `https://sso.yourdomain.tld/realms/pi5/account/`, and add a second factor to it under **Account security > Signing in > Set up Authenticator application**. If only that page fails, you are missing the Keycloak allow-rules in Part 16's `nginx.conf`.
10. Register Grafana as a client (OpenID Connect, Client authentication ON, only Standard flow, valid redirect URI `https://grafana.yourdomain.tld/login/generic_oauth`, with an underscore). Copy the client secret and add the Grafana env vars below.
11. Register Portainer as a client (Client authentication ON, only Standard flow, redirect URI `https://portainer.yourdomain.tld`, without a trailing slash). In Portainer go to **Settings > Authentication > OAuth > Custom** and set:
    - Authorization URL: `https://sso.yourdomain.tld/realms/pi5/protocol/openid-connect/auth`
    - Access Token URL: `https://sso.yourdomain.tld/realms/pi5/protocol/openid-connect/token`
    - Resource URL: `https://sso.yourdomain.tld/realms/pi5/protocol/openid-connect/userinfo`
    - Redirect URL: `https://portainer.yourdomain.tld`
    - Logout URL: `https://sso.yourdomain.tld/realms/pi5/protocol/openid-connect/logout?client_id=portainer&post_logout_redirect_uri=https%3A%2F%2Fportainer.yourdomain.tld`
    - User Identifier: `email`, Scopes: `openid profile email`
    - Enable **Automatic user provisioning**. After the first OAuth login, log in with internal auth as admin and promote the new user to administrator.
12. Connect Nextcloud, keeping your existing account and files. Your Keycloak username must be exactly the same as your Nextcloud username.
    - Back up the database and `config.php` first (commands in the post).
    - Register the client `nextcloud` in Keycloak (Client authentication ON, only Standard flow, valid redirect URI `https://cloud.yourdomain.tld/apps/user_oidc/code`, valid post logout redirect URI `https://cloud.yourdomain.tld/*`).
    - Install the app, and make sure that a wrong setting can't create a new, empty account:
      ```console
      $ sudo docker exec -u www-data nextcloud php occ app:install user_oidc
      $ sudo docker exec -u www-data nextcloud php occ config:system:set user_oidc disable_account_creation --type=boolean --value=true
      ```
    - In Nextcloud, go to **Administration settings > OpenID Connect** and add a provider:
      - Identifier: `Keycloak`, Client ID: `nextcloud`, and the client secret
      - Discovery endpoint: `https://sso.yourdomain.tld/realms/pi5/.well-known/openid-configuration`
      - Scope: `openid email profile`, User ID mapping: `preferred_username`
      - **Use unique user ID: off**; prefix, group provisioning and Bearer token check: off
    - Test it in a private window. Once it works, you can skip Nextcloud's own login page:
      ```console
      $ sudo docker exec -u www-data nextcloud php occ config:app:set --type=string --value=0 user_oidc allow_multiple_user_backends
      ```
    - The password login stays available at `https://cloud.yourdomain.tld/login?direct=1`, and Keycloak's second factor doesn't protect it. Turn on TOTP in Nextcloud too (**Personal settings > Security**).

## Upgrade
The version is pinned, so you have to raise it yourself. Watch the [Keycloak releases](https://github.com/keycloak/keycloak/releases) for security fixes, and make a backup every time:
1. Stop the stack in Portainer.
2. `cd /mnt/storage/docker/keycloak && sudo cp -a h2 h2-backup-<old-version>`
3. Change the image tag, deploy, and follow `sudo docker logs -f keycloak`. Don't restart it while it converts the database.

To go back, restore the backup and the old version together. If the log says `Wrong user name or password`, `KC_DB_USERNAME` / `KC_DB_PASSWORD` don't match the ones the database was created with. Databases created before 26.2 use `sa` / `password`, as in the compose file.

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

**[Part 2](../part-02-docker-portainer/) Portainer**: no file changes; OAuth is configured in the Portainer UI (step 11). Portainer also needs a hostname in the Cloudflare tunnel or in NGINX.

**[Part 6](../part-06-nextcloud/) Nextcloud**: no file changes; the login is configured with `occ` and in the Nextcloud UI (step 12).
