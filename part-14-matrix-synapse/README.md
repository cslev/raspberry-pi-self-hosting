# Part 14 — Matrix Synapse homeserver with Keycloak SSO and federation

![No central post office: just neighbours, passing sealed letters house to house.](hero.webp)

> Blog post: [Part 14 — How I Run My Entire Digital Life on a Raspberry Pi: Host Your Own Secure Chat Server for True Privacy](https://cslev.vip/blog/raspberry-pi-self-hosting-part-14/)

## What this sets up
A federated Matrix homeserver (Synapse) with logins through Keycloak. Cloudflare Tunnel allows one port per hostname, so the client API (8008) and federation (8448) get separate subdomains, and a Cloudflare Worker serves `/.well-known/matrix/*` to send federation traffic to the federation subdomain. The container resolves DNS through dnscrypt-proxy rather than Pi-hole.

The post's UPDATE 2 explains that the author later shut Synapse down on the Pi: after about a month it was using nearly all of the Pi's memory. The setup still works, but it fits better on a bigger machine or a Pi running fewer services.

## Files
| File | Goes to (on the Pi) | Notes |
| --- | --- | --- |
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack `matrix` | Includes the UPDATE: `dns: 172.30.1.4` (dnscrypt-proxy) |
| [`homeserver.yaml.snippet`](homeserver.yaml.snippet) | Merge into `/mnt/storage/docker/matrix/homeserver.yaml` | `server_name`, `public_baseurl`, listeners, `oidc_providers` |
| [`cloudflare-worker/worker.js`](cloudflare-worker/worker.js) | Cloudflare Worker (not on the Pi) | Serves `/.well-known/matrix/server` and `/client` |

## Prerequisites
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`.
- [Part 3](../part-03-pihole-dnscrypt/): dnscrypt-proxy at `172.30.1.4` (see the changes below).
- [Part 4](../part-04-cloudflare-tunnel-ssh/): Cloudflare Tunnel.
- [Part 12](../part-12-keycloak/): Keycloak with a realm (the post uses `pi5`).

## Configure
1. Generate the base config (creates `homeserver.yaml`, the log config and the signing key):
   ```console
   $ cd /mnt/storage/docker && mkdir matrix
   $ sudo docker run -it --rm -v ./matrix:/data \
       -e SYNAPSE_SERVER_NAME=<your-matrix-domain> -e SYNAPSE_REPORT_STATS=yes \
       matrixdotorg/synapse:latest generate
   ```
2. In Keycloak, create an OpenID Connect client named `matrix` with Client authentication ON:
   - Root URL / Home URL: `https://<your-matrix-domain>/`
   - Valid redirect URIs: `https://<your-matrix-domain>/_synapse/client/oidc/callback`
   - Valid post logout redirect URIs: `https://<your-keycloak-domain>/realms/<your-realm>/protocol/openid-connect/logout?post_logout_redirect_uri=https%3A%2F%2F<your-matrix-domain>%2F`
   - Web origins: `https://<your-matrix-domain>`
3. Merge `homeserver.yaml.snippet` into `/mnt/storage/docker/matrix/homeserver.yaml`. Fill in the domains, the realm and the client secret.
4. Replace `<your-matrix-domain>` in the compose file and deploy the stack.
5. In the Cloudflare tunnel, add two public hostnames: the Matrix domain pointing to `172.30.1.23:8008` and a federation domain pointing to `172.30.1.23:8448`.
6. Create a Cloudflare Worker (Hello World template, deploy, then **Edit code**), paste `worker.js` and fill in both domains. Under **Domains & Routes**, add a route `<your-matrix-domain>/.well-known/matrix/*` on your zone.
7. Restart the stack. Log in with Element (or any client) via **Continue with Keycloak**, then check federation at https://federationtester.matrix.org.

## Changes to earlier parts
The post's UPDATE moves Matrix's DNS to dnscrypt-proxy (`dns: 172.30.1.4` in this compose file). Docker's `dns:` option takes only an IP, not a port, so dnscrypt-proxy must listen on 53. [Part 3](../part-03-pihole-dnscrypt/) already sets it up that way, so nothing below is needed if you followed the current version of it.

**Only if your dnscrypt-proxy still listens on `5053`** (an earlier version of Part 3):

**[Part 3](../part-03-pihole-dnscrypt/) `dnscrypt-proxy.toml`** (`/mnt/storage/docker/dns/dnscrypt-proxy/config/`): change the listen port from 5053 to 53:
```toml
listen_addresses = ['0.0.0.0:53']
```

**[Part 3](../part-03-pihole-dnscrypt/) DNS stack `docker-compose.yml`**: point Pi-hole's upstream at the new port:
```yaml
- "FTLCONF_dns_upstreams=172.30.1.4#53"
```

**[Part 3](../part-03-pihole-dnscrypt/) `pihole.toml`** (`/mnt/storage/docker/dns/pihole/config/`). Only needed if your compose file has no `FTLCONF_dns_upstreams` (for example, it still uses the old `DNS1`, which Pi-hole v6 ignores) and the upstream was set in the UI or this file:
```toml
[dns]
  upstreams = [
    "172.30.1.4#53"
  ] ### CHANGED, default = []
```

Then fully stop the DNS stack, make the edits and start it again (according to the post, restarting from Portainer did not pick up the changes). Check that resolution works both from the Pi against `172.30.1.4` and across the LAN.
