# Instructions for AI agents working in this repo

This repo is the companion to the "How I Run My Entire Digital Life on a Raspberry Pi" blog series (https://cslev.vip/blog/raspberry-pi-self-hosting-part-1/). Each `part-NN-*/` directory holds the compose files and configs from one post. Read the root `README.md` for the layout.

## What the files are

- They are the **example setups from the blog posts**, with placeholders (`yourdomain.tld` and its subdomains such as `sso.yourdomain.tld`, `CHANGE_ME`, `172.30.1.x`). Keep it that way: **never commit real domains, passwords, tokens, keys or certificates.** Real values belong in an untracked `.env` (gitignored) or on the Pi only.
- The blog post is the source of truth for intent. When the files and the post disagree, flag it instead of silently picking one.

## When editing

- **Don't rename part directories.** The blog posts and other READMEs link to them.
- Keep the header comment at the top of each config file (part, blog post URL, Pi path).
- The repo and the posts must stay in sync. The author updates the posts whenever something changes, so there are no "changed since the post" markers or sections. If a fix makes a file differ from what the post shows, fix the post in the same change. If you can't edit the post, tell the author exactly which post and snippet need the update.
- If a change to one part affects another (shared network, nginx zones in Part 16, Prometheus scrape jobs in Part 10, DNS in Part 3/17), update both and mark the line in the other part with `# Part N`.
- Static IPs on `pi_docker_network` (`172.30.1.0/24`) must stay unique across all compose files. Check with `grep -rn "ipv4_address" part-*/` before assigning one.
- Keep READMEs short. The blog has the long explanation.
- **Never hard-code the number of services or parts** ("20 services", "twenty parts", "all 20 posts") in READMEs, comments, alt text or captions. The series is ongoing and keeps growing, so any count goes stale. Say "the services in this series" or similar instead. When a new part is added, add its row to the table in the root `README.md`.

## Validating

- Compose: `docker compose -f part-NN-*/docker-compose.yml config -q` (warnings about unset variables are fine).
- Other YAML: `python3 -c 'import yaml,sys; yaml.safe_load(open(sys.argv[1]))' <file>`.
- NGINX: test inside the running container on the Pi: `docker exec nginx nginx -t`.

## Git

- Don't commit or push unless the user asks for that specific commit.
- Always commit in the name of the GitHub repo author (`cslev`) **ONLY**, using the existing git config (`user.name`/`user.email`). Don't override the author, and don't add `Co-Authored-By` or any other author/attribution trailers, even if your tooling suggests them.
- Keep commit messages to a short summary line.
