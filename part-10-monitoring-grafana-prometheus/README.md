# Part 10 — Monitoring with Grafana, Prometheus, Node Exporter and Smartctl Exporter

![The Pi never gets a day off, so I gave it a weather station.](hero.webp)

> Blog post: [Part 10 — How I Run My Entire Digital Life on a Raspberry Pi: Effortless Device Monitoring with Grafana, Node Exporter, and Prometheus](https://cslev.vip/blog/raspberry-pi-self-hosting-part-10/)

## What this sets up
A monitoring stack: Node Exporter (host metrics, host networking), Smartctl Exporter (S.M.A.R.T. disk health, privileged), Prometheus scraping them every 30 seconds (disk health every 2 minutes) and keeping 30 days, and Grafana. Grafana gets its data source, the "Pi overview" dashboard, the alert rules and the Gotify connection from files, so there is nothing to click together. The dashboard can also be a tab in Home Assistant.

## Files
| File | Goes to (on the Pi) | Notes |
|---|---|---|
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack | Four services |
| [`prometheus/prometheus.yml`](prometheus/prometheus.yml) | `/mnt/storage/docker/monitoring/prometheus/prometheus.yml` | Create before deploying |
| [`grafana/provisioning/`](grafana/provisioning/) | `/mnt/storage/docker/monitoring/provisioning/` | Data source, dashboard, alert rules, Gotify contact point |
| [`nginx/conf.d/grafana.conf`](nginx/conf.d/grafana.conf) | Part 16's `conf.d` directory | Only if you use NGINX; replace `grafana.yourdomain.tld`, `ha.yourdomain.tld` and `192.168.22.70`. Needs Part 16's `bot-defense.inc` and `bot-defense-php.inc`. |

## Prerequisites
- [Part 1](../part-01-hardware-encrypted-storage/): encrypted storage at `/mnt/storage`.
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`. Node Exporter listens on the bridge IP 172.30.1.1 only.
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at 172.30.1.3.
- [Part 4](../part-04-cloudflare-tunnel-ssh/): Cloudflare tunnel, or [Part 16](../part-16-nginx-remote-access/) for NGINX.
- [Part 9](../part-09-gotify/): Gotify at 172.30.1.15, for alert notifications.
- Optional: [Part 8](../part-08-home-assistant/) for the Home Assistant tab.

## Configure
1. Create the directories. Prometheus runs as user 65534, Grafana as user 472 in group 0 (root):
   ```console
   # mkdir -p /mnt/storage/docker/monitoring/{prometheus/data,grafana,provisioning}
   # chown 65534:65534 /mnt/storage/docker/monitoring/prometheus/data
   # chmod 775 /mnt/storage/docker/monitoring/grafana
   ```
2. Copy the config files (from this directory):
   ```console
   # cp prometheus/prometheus.yml /mnt/storage/docker/monitoring/prometheus/
   # cp -r grafana/provisioning/. /mnt/storage/docker/monitoring/provisioning/
   ```
3. In Gotify, create an application for Grafana and copy its token (it is shown only once).
4. In `docker-compose.yml`, set `GF_SERVER_ROOT_URL`, `GF_SECURITY_ADMIN_PASSWORD` (only used on the first start) and `GOTIFY_TOKEN`.
5. Deploy the stack in Portainer (or `docker compose up -d`) and check each container's logs.
6. Remote access: add a **Published application** route in the Cloudflare tunnel pointing to `http://172.30.1.20:3000`, or use the NGINX server block. With `GF_SECURITY_COOKIE_SECURE=true` you can only log in over HTTPS.
7. Log in as `admin`, open **Dashboards > Pi overview**, and send a test message from **Alerting > Notification configuration > Contact points > Gotify**.
8. Home Assistant tab: on the dashboard, open the arrow next to the share icon, choose **Share externally** and copy the link. In Home Assistant, add a **Webpage** dashboard (**Settings > Dashboards > Add dashboard**) with that link. Anyone who has the link can see the dashboard, so keep it private.

## Adapt to your Pi
- The dashboard and the storage alert use the mount points `/` and `/mnt/storage`, and the network graph uses `eth0` and `wlan0`.
- "SSD wear" and "SSD media errors" are NVMe values; SATA disks don't report them this way.
- "Fan" reads the Raspberry Pi 5 fan connector.
- Edits made in the browser are saved in Grafana's database. A later change to `pi-overview.json` overwrites them.

## Changed by later parts
Already in the files here, marked with a `# Part N` comment and commented out until you need them:
- [Part 12](../part-12-keycloak/): Keycloak SSO env vars for Grafana in `docker-compose.yml`.
- [Part 15](../part-15-cadvisor/): the `cAdvisor` scrape job in `prometheus/prometheus.yml`.
