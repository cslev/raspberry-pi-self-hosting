# Part 10 — Monitoring with Grafana, Prometheus, Node Exporter and Smartctl Exporter

![The Pi never gets a day off, so I gave it a weather station.](hero.webp)

> Blog post: [Part 10 — How I Run My Entire Digital Life on a Raspberry Pi: Effortless Device Monitoring with Grafana, Node Exporter, and Prometheus](https://cslev.vip/blog/raspberry-pi-self-hosting-part-10/)

## What this sets up
A monitoring stack: Node Exporter (host metrics, host networking), Smartctl Exporter (S.M.A.R.T. disk health, privileged), Prometheus scraping both every 5 seconds, and Grafana for dashboards and alerting. Grafana is exposed through the Cloudflare tunnel behind a Cloudflare Zero Trust email-OTP policy, and an alert rule sends notifications to Gotify.

## Files
| File | Goes to (on the Pi) | Notes |
|---|---|---|
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack | Four services |
| [`prometheus/prometheus.yml`](prometheus/prometheus.yml) | `/mnt/storage/docker/monitoring/prometheus/prometheus.yml` | Create before deploying |

## Prerequisites
- [Part 1](../part-01-hardware-encrypted-storage/): encrypted storage at `/mnt/storage`.
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`. Node Exporter is scraped on the bridge IP 172.30.1.1.
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at 172.30.1.3.
- [Part 4](../part-04-cloudflare-tunnel-ssh/): Cloudflare tunnel.
- [Part 9](../part-09-gotify/): Gotify, for alert notifications.

## Configure
1. Copy `prometheus/prometheus.yml` to `/mnt/storage/docker/monitoring/prometheus/prometheus.yml` before deploying.
2. Create Grafana's data directory as root with group write access:
   ```console
   # mkdir -p /mnt/storage/docker/monitoring/grafana/
   # chmod -R 775 /mnt/storage/docker/monitoring/grafana
   ```
3. Deploy: `docker compose up -d` (or deploy the stack in Portainer) and check each container's logs.
4. Add a Cloudflare tunnel public hostname pointing to `http://172.30.1.20:3000`.
5. Optional but recommended: in Cloudflare Zero Trust, create a self-hosted Access application for the Grafana hostname with an Allow policy that includes only your email address (one-time PIN login).
6. Log in to Grafana as `admin`/`admin` and change the password.
7. Add a Prometheus data source with URL `http://172.30.1.22:9090`, then import community dashboards from grafana.com (e.g. a Node Exporter dashboard) by ID.
8. Alerts to Gotify: create a Gotify application for Grafana, add a Grafana contact point named Gotify with the Webhook integration and your Gotify URL plus the app token, then create an alert rule (the post uses CPU load above 70 with a 5-minute pending period and a 1-minute evaluation group) that uses that contact point.

## Changed by later parts
Already merged into the files here, marked with a `# Part N` comment:
- [Part 12](../part-12-keycloak/): Keycloak SSO env vars for Grafana (commented out in `docker-compose.yml` until you have set up Keycloak).
- [Part 15](../part-15-cadvisor/): the `cAdvisor` scrape job in `prometheus/prometheus.yml`.
