# Part 14 — Matrix Synapse homeserver with Keycloak SSO and federation

![No central post office: just neighbours, passing sealed letters house to house.](hero.webp)

> Blog post: [Part 14 — How I Run My Entire Digital Life on a Raspberry Pi: Host Your Own Secure Chat Server for True Privacy](https://cslev.vip/blog/raspberry-pi-self-hosting-part-14/)

## What this sets up
A federated Matrix homeserver (Synapse) with logins through Keycloak. Clients and other Matrix servers share one Cloudflare Tunnel hostname: Synapse serves `/.well-known/matrix/server` itself (`serve_server_wellknown: true`), which sends federation traffic to port 443 instead of 8448. The container resolves DNS through dnscrypt-proxy rather than Pi-hole, because Matrix's flood of queries runs into Pi-hole's rate limit.

**Mind the memory:** the author shut Synapse down on the Pi, because after about a month it was using nearly all of the memory. The setup fits better on a bigger machine or a Pi running fewer services.

## Files
| File | Goes to (on the Pi) | Notes |
| --- | --- | --- |
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack `matrix` | `dns: 172.30.1.4` is dnscrypt-proxy, not Pi-hole |
| [`homeserver.yaml.snippet`](homeserver.yaml.snippet) | Merge into `/mnt/storage/docker/matrix/homeserver.yaml` | `server_name`, `public_baseurl`, `serve_server_wellknown`, listener, `oidc_providers` |

## Prerequisites
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`.
- [Part 3](../part-03-pihole-dnscrypt/): dnscrypt-proxy at `172.30.1.4`, listening on port 53.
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
   - Valid post logout redirect URIs: leave empty, Synapse doesn't use it
   - Web origins: `https://<your-matrix-domain>`
3. Merge `homeserver.yaml.snippet` into `/mnt/storage/docker/matrix/homeserver.yaml`. Fill in the domains, the realm and the client secret.
4. Replace `<your-matrix-domain>` in the compose file and deploy the stack.
5. In the Cloudflare tunnel, add one public hostname: the Matrix domain pointing to `http://172.30.1.23:8008`.
6. Check that `curl https://<your-matrix-domain>/.well-known/matrix/server` returns `{"m.server":"<your-matrix-domain>:443"}`.
7. Log in with Element (or any client) via **Continue with Keycloak**, then check federation at https://federationtester.matrix.org.
