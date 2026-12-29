# Part 4 — Remote access with Cloudflare Tunnel (and SSH through it)

![Two ways into the house: dig a tunnel, or hire a doorman.](hero.webp)

> Blog post: [Part 4 — How I Run My Entire Digital Life on a Raspberry Pi: Make it accessible from outside](https://cslev.vip/blog/raspberry-pi-self-hosting-part-4/)

## What this sets up
A `cloudflared` container that opens an outbound tunnel to Cloudflare, so services on the Pi are reachable from the internet without a public IP or port forwarding (it works behind CG-NAT). The first public hostname exposes the Pi's SSH server, reached from clients through `cloudflared access ssh`. Later parts add a public hostname per service to the same tunnel.

The alternative, NGINX as a reverse proxy when you have a public IP, is covered in [Part 16](../part-16-nginx-remote-access/).

## Files
| File | Goes to | Notes |
|------|---------|-------|
| [docker-compose.yml](docker-compose.yml) | Portainer stack `cloudflared` | Needs the `CLOUDFLARE_TUNNEL_TOKEN` environment variable. |
| [client/ssh_config.snippet](client/ssh_config.snippet) | `~/.ssh/config` on your client machine, not the Pi | Replace `yourdomain.tld`. |

## Prerequisites
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`.
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at `172.30.1.3`, used as the container's DNS server.
- A domain registered with Cloudflare or using Cloudflare's name servers, and a free Cloudflare account.

## Configure
1. In the Cloudflare dashboard, go to **Networking > Tunnels** ([direct link](https://dash.cloudflare.com/?to=/:account/tunnels)), create a tunnel (type **Cloudflared**, if asked), give it a name, and choose Docker as the environment. Copy the token from the command shown. The post's screenshots show the 2025 layout, when tunnels lived in the separate Zero Trust dashboard.
2. In Portainer, create a stack named `cloudflared` with `docker-compose.yml`, and add an environment variable `CLOUDFLARE_TUNNEL_TOKEN` holding the token. (With the CLI, put it in a `.env` file next to the compose file and run `docker compose up -d`.)
3. Deploy and check the logs, then confirm the tunnel shows as healthy in the dashboard. If your ISP or router breaks QUIC, uncomment `--protocol http2` in the `command:` line.
4. Add a route for SSH: select the tunnel, **Routes** tab > **Add route** > **Published application** (called *Configure > Public Hostname* in the 2025 dashboard). Subdomain e.g. `callisto`, your domain, service type **SSH**, address `172.30.1.1:22` (the Docker network's bridge IP, reachable from the container).
5. On the client: install `cloudflared` (e.g. `cloudflared-linux-amd64.deb` from the Cloudflare releases), create a key pair with `ssh-keygen`, and copy the public key to the Pi's `~/.ssh/authorized_keys` over the LAN (`chmod 700 ~/.ssh` on the Pi).
6. Once the key login works, turn off password logins on the Pi: set `PasswordAuthentication no` in `/etc/ssh/sshd_config`, then `sudo sshd -t && sudo systemctl reload ssh`. `sudo sshd -T | grep -i passwordauthentication` must print `no`; if not, a file in `/etc/ssh/sshd_config.d/` overrides it.
7. Add `client/ssh_config.snippet` to `~/.ssh/config`. `ProxyCommand` finds `cloudflared` on your `PATH`; if it doesn't, put the full path there (`which cloudflared`).
8. Connect with `ssh callisto` and accept the host key the first time.
