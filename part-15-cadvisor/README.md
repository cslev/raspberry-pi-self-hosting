# Part 15 — cAdvisor per-container metrics

![Somebody has to walk the enclosures and see who's eating what.](hero.webp)

> Blog post: [Part 15 — How I Run My Entire Digital Life on a Raspberry Pi: Monitor the Monitors — Real-Time Docker Metrics with cAdvisor](https://cslev.vip/blog/raspberry-pi-self-hosting-part-15/)

## What this sets up
cAdvisor, which discovers every running container and exposes per-container CPU, memory, disk and network metrics. Prometheus from Part 10 scrapes it, and a community Grafana dashboard shows the data. Expect cAdvisor itself to be one of the heaviest CPU users on the Pi. The post also covers Graylog, but only to argue that it is too heavy for a Pi already running this stack, so there is nothing to deploy for it.

## Files
| File | Goes to (on the Pi) | Notes |
| --- | --- | --- |
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack `cadvisor` | Privileged, read-only host mounts, publishes port 8080 |

## Prerequisites
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`.
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at `172.30.1.3`.
- [Part 10](../part-10-monitoring-grafana-prometheus/): Prometheus and Grafana.

## Configure
1. Deploy the stack (no placeholders to replace).
2. Add the cAdvisor scrape job to Prometheus (below) and restart Prometheus.
3. In Grafana, import the community [cAdvisor exporter dashboard (ID 14282)](https://grafana.com/grafana/dashboards/14282-cadvisor-exporter/).
4. Optional: set up Grafana alerts for containers that suddenly eat CPU or memory.

## Changes to earlier parts
_Already merged into the earlier part's files, each marked with a `# Part N` comment (where the change is optional, it is left commented out). The snippets below show what the post asks for._
**[Part 10](../part-10-monitoring-grafana-prometheus/) `prometheus.yml`**: add this job under `scrape_configs:` in `/mnt/storage/docker/monitoring/prometheus/prometheus.yml`.
```yaml
  - job_name: 'cAdvisor' #for cadvisor
    static_configs:
      - targets: ['172.30.1.24:8080']
```
