# Part 9 — Gotify push notifications

![Your own village bell: it rings for you, and nobody else listens in.](hero.webp)

> Blog post: [Part 9 — How I Run My Entire Digital Life on a Raspberry Pi: Real-Time Notifications with Gotify](https://cslev.vip/blog/raspberry-pi-self-hosting-part-9/)

## What this sets up
A self-hosted Gotify server for push notifications, reachable through the Cloudflare tunnel or NGINX. Scripts and services send messages to an "application" token over HTTPS, and the Android app or web UI shows them. Later parts send alerts here: Grafana in [Part 10](../part-10-monitoring-grafana-prometheus/) and Watchtower in [Part 11](../part-11-watchtower/).

## Files
| File | Goes to (on the Pi) | Notes |
|---|---|---|
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack named `gotify` | Data in `/mnt/storage/docker/gotify` |
| [`examples/send_notification.py`](examples/send_notification.py) | Anywhere with Python and `requests` | Example client from the post |
| [`nginx/conf.d/gotify.conf`](nginx/conf.d/gotify.conf) | Part 16's `conf.d` directory | Only if you use NGINX; replace `gotify.yourdomain.tld`. Needs Part 16's `bot-defense.inc` and `bot-defense-php.inc`. |

## Prerequisites
- [Part 1](../part-01-hardware-encrypted-storage/): encrypted storage at `/mnt/storage`.
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`.
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at 172.30.1.3.
- [Part 4](../part-04-cloudflare-tunnel-ssh/): Cloudflare tunnel.
- Optional: [Part 16](../part-16-nginx-remote-access/) for NGINX.

## Configure
1. Deploy: `docker compose up -d` (or deploy the stack in Portainer). `restart: always` is deliberate: Gotify sometimes errors after a reboot and recovers on restart.
2. Remote access: add a **Published application** route in the Cloudflare tunnel pointing to `http://172.30.1.15:80`, or use the NGINX server block. No ports are exposed on the host.
3. Log in with `admin`/`admin` and change the password immediately; the container is reachable from the internet. The `GOTIFY_DEFAULTUSER_*` variables are only needed for the first start and can be removed afterwards.
4. Create a user, **log in as that user**, and create an application (e.g. "my python code"); only the user who created an application sees its messages. Copy the token right away, it is only shown once.
5. Send a test message:
   ```console
   # curl "https://[YOUR_GOTIFY_DOMAIN]/message" \
     -H "X-Gotify-Key: [YOUR_APP_TOKEN]" \
     -F "title=Machine learning" \
     -F "message=Training the new LLM is finally ready" \
     -F "priority=5"
   ```
   or fill in the placeholders in `examples/send_notification.py` and run it.
6. Install the [Gotify app](https://github.com/gotify/android) on your Android phone (there is no official iPhone app) and point it at your Gotify domain.
