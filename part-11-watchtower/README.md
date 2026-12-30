# Part 11 — Automatic container updates with Watchtower

![Somebody has to check the harbour at 4 a.m. It might as well be a container.](hero.webp)

> Blog post: [Part 11 — How I Run My Entire Digital Life on a Raspberry Pi: Keep Your Containers Fresh with Watchtower](https://cslev.vip/blog/raspberry-pi-self-hosting-part-11/)

## What this sets up
Watchtower checks every running container for newer images daily at 04:17, pulls the ones that are at least 24 hours old, recreates the containers and deletes the old images. It uses the maintained `nickfedor/watchtower` fork (the original `containrrr/watchtower` was archived in December 2025) and reports to Gotify through a Shoutrrr notification URL.

## Files
| File | Goes to (on the Pi) | Notes |
|---|---|---|
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack named `watchtower` | Replace `CHANGE_ME` with your Gotify application token |

## Prerequisites
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`.
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at 172.30.1.3.
- [Part 9](../part-09-gotify/): Gotify at 172.30.1.15.

## Configure
1. In Gotify, create an application for Watchtower and copy its token into `WATCHTOWER_NOTIFICATION_URL` in place of `CHANGE_ME`. Keep `?disabletls=yes`: Gotify is reached over plain HTTP inside the Docker network, and without it no notifications arrive.
2. Adjust `WATCHTOWER_SCHEDULE` if needed (6-field cron syntax, seconds first). Avoid the top of the hour, when GitHub's registry throttles requests.
3. Adjust `WATCHTOWER_COOLDOWN_DELAY` if needed. It holds back every update, including security fixes, until the image is that old.
4. Deploy: `docker compose up -d` (or deploy the stack in Portainer). Gotify should receive a startup notification.

Notes:
- Do not pin an `ipv4_address` for Watchtower. When it updates itself, the old instance still has the address while the new one starts, so the new container gets stuck in `Created`. Listing the network by name lets Docker assign a free IP.
- Watchtower only follows the tag in your compose files. Pin at least the major version of databases (e.g. `postgres:15`).
- The Docker socket gives Watchtower full control over the host. Do not expose the container.

### Per-container settings
Add these labels to a service in its own compose file, then redeploy it. Do not quote the values in this list format, the quotes would become part of the value and Watchtower would ignore the label.

```yaml
labels:
  - com.centurylinklabs.watchtower.enable=false         # never update
  - com.centurylinklabs.watchtower.monitor-only=true    # only notify
  - com.centurylinklabs.watchtower.cooldown-delay=72h   # own cooldown, 0 turns it off
```

Images that are rebuilt every day never get old enough for a 24-hour cooldown; set `cooldown-delay=0` for those containers.

To exclude containers in one place instead, add this to Watchtower's `environment:`, with container names separated by commas:

```yaml
- WATCHTOWER_DISABLE_CONTAINERS=homeassistant,nextcloud
```
