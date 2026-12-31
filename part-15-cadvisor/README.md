# Part 15 — cAdvisor per-container metrics

![Somebody has to walk the enclosures and see who's eating what.](hero.webp)

> Blog post: [Part 15 — How I Run My Entire Digital Life on a Raspberry Pi: Monitor the Monitors — Real-Time Docker Metrics with cAdvisor](https://cslev.vip/blog/raspberry-pi-self-hosting-part-15/)

## What this sets up
cAdvisor, which discovers every running container and exposes per-container CPU, memory, disk and network metrics. Prometheus from Part 10 scrapes it, and a Grafana dashboard shows the data. With its default settings, cAdvisor can be the heaviest CPU user on the Pi, so the compose file makes it sample every 30 seconds instead of every second (about 2% of one core for 27 containers on a Pi 5). The post also covers Graylog, but only to explain that it is too heavy for a Pi already running this stack, so there is nothing to deploy for it.

## Files
| File | Goes to (on the Pi) | Notes |
| --- | --- | --- |
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack `cadvisor` | Privileged, read-only host mounts; port 8080 is not published, because cAdvisor has no login by default |
| [`grafana/cadvisor.json`](grafana/cadvisor.json) | `/mnt/storage/docker/monitoring/provisioning/dashboards/` | Based on the community [Cadvisor exporter dashboard (ID 14282)](https://grafana.com/grafana/dashboards/14282-cadvisor-exporter/), plus two bar charts with the current CPU and memory use per container |

## Prerequisites
- [Part 2](../part-02-docker-portainer/): Docker, Portainer, the external `pi_docker_network`, and memory accounting turned on (otherwise there are no memory metrics).
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at `172.30.1.3`.
- [Part 10](../part-10-monitoring-grafana-prometheus/): Prometheus and Grafana.

## Configure
1. Deploy the stack (no placeholders to replace).
2. Add the cAdvisor scrape job to Prometheus (below) and restart it: `sudo docker restart prometheus`. Part 10's "Exporter down" alert then covers cAdvisor too.
3. Copy `grafana/cadvisor.json` to `/mnt/storage/docker/monitoring/provisioning/dashboards/`. Grafana loads it within seconds, no restart needed. Without the provisioning from Part 10, import dashboard ID `14282` in Grafana instead (without the two bar charts).
4. Optional: set up Grafana alerts for containers that suddenly eat CPU or memory.

## Changes to earlier parts
_Already merged into the earlier part's files, each marked with a `# Part N` comment (where the change is optional, it is left commented out). The snippets below show what the post asks for._
**[Part 10](../part-10-monitoring-grafana-prometheus/) `prometheus.yml`**: add this job under `scrape_configs:` in `/mnt/storage/docker/monitoring/prometheus/prometheus.yml`.
```yaml
  - job_name: 'cAdvisor' #for cadvisor
    static_configs:
      - targets: ['172.30.1.24:8080']
```
