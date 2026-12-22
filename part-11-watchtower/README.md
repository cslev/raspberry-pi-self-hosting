# Part 11 — Automatic container updates with Watchtower

![Somebody has to check the harbour at 4 a.m. It might as well be a container.](hero.webp)

> Blog post: [Part 11 — How I Run My Entire Digital Life on a Raspberry Pi: Keep Your Containers Fresh with Watchtower](https://cslev.vip/blog/raspberry-pi-self-hosting-part-11/)

## What this sets up
Watchtower checks every running container for newer images daily at 4 a.m., pulls them, recreates the containers and deletes the old images. It uses the maintained `nickfedor/watchtower` fork (the original `containrrr/watchtower` was archived in December 2025) and reports to Gotify through a Shoutrrr notification URL.

## Files
| File | Goes to (on the Pi) | Notes |
|---|---|---|
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack named `watchtower` | Replace `[YOUR_GOTIFY_APP_TOKEN]` |

## Prerequisites
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`.
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at 172.30.1.3.
- [Part 9](../part-09-gotify/): Gotify at 172.30.1.15.

## Configure
1. In Gotify, create an application for Watchtower and copy its token into `WATCHTOWER_NOTIFICATION_URL` in place of `[YOUR_GOTIFY_APP_TOKEN]`. Keep `?disabletls=yes`: Gotify is reached over plain HTTP inside the Docker network, and without it notifications fail silently.
2. Adjust `WATCHTOWER_SCHEDULE` if needed (6-field cron syntax, seconds first).
3. Deploy: `docker compose up -d` (or deploy the stack in Portainer). Gotify should receive a startup notification.

Notes:
- Do not pin an `ipv4_address` for Watchtower. When it updates itself, the renamed old instance keeps the address and the new container gets stuck in `Created`. Listing the network by name lets Docker assign a free IP.
- The commented-out `WATCHTOWER_NOTIFICATION_GOTIFY_*` variables are the deprecated legacy configuration, kept only for reference.

### Excluding containers from updates
Either add this label to the service you want Watchtower to skip, in that service's own compose file:

```yaml
labels: #to disable watchtower to update the image
  - com.centurylinklabs.watchtower.enable="false"
```

or add this to Watchtower's `environment:`, listing container names separated by commas (e.g. `watchtower,homeassistant`):

```yaml
environment:
  - WATCHTOWER_DISABLE_CONTAINERS=watchtower
```
