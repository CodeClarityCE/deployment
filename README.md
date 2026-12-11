<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/CodeClarityCE/identity/main/logo/vectorized/logo_name_white.svg">
  <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/CodeClarityCE/identity/main/logo/vectorized/logo_name_black.svg">
  <img alt="CodeClarity logo" src="https://raw.githubusercontent.com/CodeClarityCE/identity/main/logo/vectorized/logo_name_black.svg">
</picture>

# Install CodeClarity

**Secure your software, empower your team.**

[![License](https://img.shields.io/github/license/codeclarityce/deployment)](LICENSE)
[![Website](https://img.shields.io/badge/Website-Visit-blue)](https://www.codeclarity.io)

This is the operator guide for [CodeClarity](https://github.com/CodeClarityCE/codeclarity-dev), the open-source, self-hosted software composition analysis (SCA) platform: SBOM generation, vulnerability detection and license compliance for your projects, on your own servers. It installs a released instance with Docker Compose, then covers TLS, ports, secrets, optional components, monitoring and upgrades. To work on CodeClarity itself, see the [development guide](https://github.com/CodeClarityCE/codeclarity-dev/blob/develop/CONTRIBUTING.md) instead.

<details open="open">
<summary>Table of Contents</summary>

- [Install CodeClarity](#install-codeclarity)
  - [📋 System Requirements](#-system-requirements)
  - [✅ Support Matrix](#-support-matrix)
  - [⚡ Install](#-install)
  - [👤 Create the First User](#-create-the-first-user)
  - [🔒 TLS](#-tls)
  - [🔌 Ports](#-ports)
  - [🔐 Secrets](#-secrets)
  - [🦊 Self-Hosted GitLab](#-self-hosted-gitlab)
  - [🧩 Optional Components](#-optional-components)
  - [📈 Monitoring](#-monitoring)
  - [📏 Larger Instances](#-larger-instances)
  - [📚 Knowledge Database](#-knowledge-database)
  - [💾 Back Up and Restore](#-back-up-and-restore)
  - [🔄 Upgrade and Maintain](#-upgrade-and-maintain)
  - [🤝 Contributing](#-contributing)
  - [🐛 Reporting Issues](#-reporting-issues)
  - [📄 License](#-license)

</details>

## 📋 System Requirements

The default stack is designed and tested for a **reference machine**: a Raspberry Pi 5 with 8 GB of memory and an SSD (arm64). A small x86_64 machine with the same memory, such as an 8 GB laptop, runs the same stack. For more, see [Larger Instances](#-larger-instances).

- **Docker Engine** with **Docker Compose 2.24 or later**. [Docker install](https://docs.docker.com/engine/install/) | [Compose install](https://docs.docker.com/compose/install/)
- **Platform:** `linux/amd64` or `linux/arm64`. Every default image runs natively on both. CodeQL is x86_64 only and not supported on arm64 (see [Optional Components](#-optional-components)).
- **CPU:** at least 4 vCPUs. No container is limited to more than 4 CPUs, and Docker refuses to start a container whose CPU limit is above the host's count.
- **Memory:** at least 8 GB. The memory limits of the containers that run by default add up to at most 6.5 GiB, which leaves 1.5 GiB of the 8 GiB for the host. Analyses run one at a time; further submissions wait in the queue and run in turn.
- **Disk:** at least 40 GB, on SSD. About 1.5 GB of compressed images, of which CodeQL is 1.2 GB and is only downloaded with its profile, plus the 0.6 GB knowledge dump image, which stays on disk after the restore. Then the knowledge database, analyses, cached git clones and, with monitoring on, 30 days of metrics, which all grow. 100 GB is recommended.
- **Network:** inbound 80/tcp and 443/tcp (443/udp for HTTP/3, optional), plus 3001/tcp for Grafana with the monitoring profile; see [Ports](#-ports) to use others. Outbound to Docker Hub, the git hosts you analyze, the npm registry and the vulnerability sources (NVD, OSV).

Nothing else is needed on the host: no git, git-lfs, openssl or installer script.

### Measured on the reference machine

A CI job on an arm64 runner runs the default stack with the knowledge dump and the Default Analyzer on an npm project of about 1,000 dependencies. It fails if a container is killed for running out of memory, the stack's peak memory goes over 6.5 GiB, UI pages or API calls go over 1 s at p95 while the analysis runs, or the analysis does not finish.

Its measurements will be listed here once the first baseline run has recorded them.

## ✅ Support Matrix

An instance is supported when it matches every row. Bug reports from other setups are welcome, but fixes for them are not promised.

| Area          | Supported                                                                                                                   | Not supported                                                                                    |
| ------------- | --------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| Architecture  | `linux/amd64` and `linux/arm64`, every default image native on both                                                         | other architectures, images run under emulation; CodeQL on arm64                                 |
| Orchestration | Docker Engine with Docker Compose 2.24 or later, using this release's `docker-compose.yaml` (with your `.env` and profiles) | Kubernetes, Docker Swarm, Podman, Nomad, or running the services without Compose                 |
| Machine       | the [reference machine](#-system-requirements) as the minimum: 4 vCPUs, 8 GB of memory, SSD storage, or more                | less memory or CPU, or spinning disks                                                            |
| Releases      | the last two minor releases, each at its latest patch                                                                       | older minor releases, and older patches of a supported minor (upgrade to its latest patch first) |

Releases are numbered `vMAJOR.MINOR.PATCH` with a `-alpha` or `-beta` suffix before 1.0. While every release is `v0.0.x`, they are all one minor line, so only the latest release is supported. Upgrade one release at a time when the release notes say an intermediate step is needed (see [Upgrade and Maintain](#-upgrade-and-maintain)).

## ⚡ Install

1. Download `docker-compose.yaml` and `env.example` from the [latest release](https://github.com/CodeClarityCE/deployment/releases) into an empty directory. The release also has `support-bundle.sh`, which you run when [reporting a bug](#-reporting-issues). Every image in that Compose file is pinned by digest, so every install of a release runs the same images. To check where the files came from: `gh attestation verify docker-compose.yaml -R CodeClarityCE/deployment` (and the same for `env.example` and `support-bundle.sh`).
2. Save `env.example` as `.env` (`cp env.example .env`). The release asset is this repository's `.env.example`; GitHub drops the leading dot when it is uploaded, so it downloads as `env.example`. It already sets `CODECLARITY_VERSION` to the release. Set `DOMAIN` to the name the instance is reached at. HTTPS follows it (see [TLS](#-tls)).
3. Start the stack:

   ```bash
   docker compose up -d
   ```

On first start, one-shot setup jobs run before the app starts: `generate-secrets` creates the instance's secrets, the database init script creates the databases and roles, `knowledge-restore` restores the knowledge database from the knowledge dump image, `migrate` applies the migrations, `default-analyzer` creates the global "Default Analyzer", and `vulnerability-instance-backfill` writes the vulnerability instance rows of past analyses that have none (after an upgrade, so the organization vulnerability list covers existing analyses; it does nothing once every analysis has its rows). Nothing prompts and no file is rewritten. If a job fails, the app services stay stopped and the job's error is in `docker compose logs <job>`.

Running `docker compose up -d` again is always safe: each job finds its work done and does nothing.

## 👤 Create the First User

A new instance has no accounts. Create one, then log in at `https://<DOMAIN>`:

```bash
docker compose run --rm api create-user --email you@example.com --name "Your Name" --password 'a-long-password'
```

`--name` takes a first and a last name, as signup does. The user is activated and verified, so no mail server is needed, and owns a personal organization. Running it again for an existing email changes nothing; add `--reset-password` to set a new password. To keep the password out of your shell history, pass it as `CREATE_USER_PASSWORD` instead: `docker compose run --rm -e CREATE_USER_PASSWORD api create-user ...`. `CREATE_USER_EMAIL` and `CREATE_USER_NAME` in `.env` are defaults for the other two flags.

## 🔒 TLS

Caddy, in the `frontend` service, serves HTTPS for `DOMAIN` with no extra steps:

- `DOMAIN=localhost`: a certificate from Caddy's internal certificate authority, so your browser asks you to trust it. Its root is in the `codeclarity_caddy_data` volume: `docker compose exec frontend cat /data/caddy/pki/authorities/local/root.crt`.
- A public name: a certificate from Let's Encrypt (or ZeroSSL), renewed automatically. DNS for the name must point at this host, and ports 80 and 443 must be reachable from the internet.
- Your own certificate: set `TLS_CERT` (full chain) and `TLS_KEY` in `.env` as PEM in double quotes, both or neither, then `docker compose up -d`. Caddy serves them for `DOMAIN` and does not request a certificate. Do the same after renewing them. Compose copies them into the container from `.env`; no file is mounted from the host.

To try a public name without hitting Let's Encrypt's rate limits, set `ACME_CA=https://acme-staging-v02.api.letsencrypt.org/directory`, run `docker compose up -d`, and check that `docker compose logs frontend` shows `certificate obtained successfully` and that `curl -kv https://<DOMAIN>/ 2>&1 | grep issuer` names a staging issuer (`(STAGING)`). Then remove `ACME_CA` and run `docker compose up -d` again; Caddy gets a trusted certificate.

## 🔌 Ports

Caddy publishes HTTP on 80 and HTTPS on 443, and Grafana on 3001, which answers only with the [monitoring](#-monitoring) profile. The API has no port of its own: it is at `https://<DOMAIN>/api`. When 80 or 443 is taken on the host, set another in `.env`, then `docker compose up -d`:

```bash
HTTP_PORT=8080
HTTPS_PORT=8443
HTTP3_PORT=8443
```

The instance is then at `https://<DOMAIN>:8443`, and `http://<DOMAIN>:8080` redirects there. Links in emails use the same port. Leave `HTTPS_PORT` unset for 443: setting it to 443 adds `:443` to those URLs.

Automatic certificates for a public `DOMAIN` need ports 80 and 443 reachable from the internet as themselves. Behind other ports, use your own certificate (`TLS_CERT` and `TLS_KEY`, see [TLS](#-tls)), or forward 80 and 443 to the published ports.

### Behind a proxy

The API limits sign-ins, registrations and account emails per client address, so it needs the address of each user. When a proxy or load balancer runs in front of Caddy, list it in `.env`, then `docker compose up -d`:

```bash
TRUSTED_PROXIES="10.0.0.5 10.0.0.6"
```

- List IP addresses or ranges separated by spaces. Commas (as in `GITLAB_ALLOWED_PRIVATE_HOSTS`) and host names do not work. With several proxies in a row, list them all.
- A bad value keeps Caddy from starting, so the whole site is down; `docker compose logs frontend` shows why.
- The proxy must add the client's address to `X-Forwarded-For` and pass the browser's `Host` header through unchanged.
- Use the address Caddy sees the proxy at: `remote_ip` in `docker compose logs frontend`. `client_ip` on the same line is the address the API gets, so check there that it is the user's.
- List only proxies, never `0.0.0.0/0` or a range that also contains users. Caddy skips listed addresses when it looks for the client, so a user in such a range can choose the address they are counted under.
- For a proxy on the same host, Caddy may see the gateway of the Docker network. Other clients can have that address too. List it only when nothing but the proxy can reach the published ports.

Without this setting, Caddy ignores `X-Forwarded-For`. Every user behind the proxy then counts as one client, and together they get 20 sign-ins a minute.

Docker can hide client addresses in the same way, with no proxy of yours:

- **IPv6:** the stack's network is IPv4-only, so by default Docker [passes connections to the host's IPv6 addresses on to the container's IPv4 address](https://docs.docker.com/engine/network/port-publishing/) through its userland proxy. Caddy may then see one gateway address for all IPv6 clients, which share one limit. If that matters, publish the instance on IPv4 only (no `AAAA` record for `DOMAIN`).
- **Rootless Docker:** published ports [do not pass on client addresses by default](https://docs.docker.com/engine/security/rootless/troubleshoot/#docker-run--p-does-not-propagate-source-ip-addresses).

## 🔐 Secrets

Every secret is generated on first start into the `codeclarity_secrets` Docker volume and never regenerated: the Postgres, role, pgbouncer and RabbitMQ passwords, the JWT signing keys, the internal certificate authority with the Postgres and RabbitMQ certificates, the cookie secret, the Grafana admin password, and the key that encrypts secrets the API stores (GitHub and GitLab integration tokens, ticket integration credentials and model endpoint keys), which only the API, the `migrate` job, the downloader and the AI scan service mount. Each service mounts a volume holding only what it reads. No secret lives in this repository or in `.env`.

The Grafana admin password (user `admin`) is printed by:

```bash
docker compose run --rm --no-deps --entrypoint cat grafana /run/codeclarity/admin_password
```

[Back up the `codeclarity_secrets` volume with the database](#-back-up-and-restore): a restored database without its secrets locks the services out, and stored keys cannot be decrypted without that encryption key. If the encryption key is lost, the encrypted secrets are lost with it: private repositories stop cloning and ticket integrations stop syncing until an organization admin enters each token again.

## 🦊 Self-Hosted GitLab

A GitLab integration's instance URL must use `https` and resolve to a public address. The API checks it when the integration is linked or its token is replaced, and again on every call to the instance (token checks, repository sync, project import), connecting only to the address it checked. The downloader reads the same setting for the repositories it clones. This stops a user from making CodeClarity call an internal address with a GitLab URL.

A GitLab on your private network, or served over plain `http`, needs its host listed in `.env`, then `docker compose up -d`:

```bash
GITLAB_ALLOWED_PRIVATE_HOSTS=gitlab.internal.example,10.0.0.5
```

Entries are host names or IP addresses, comma-separated, matched against the host of the instance URL (without the port). Only list hosts you run: a listed host may resolve to any address. Empty by default.

## 🤖 AI Scans (preview)

AI scans are off by default. Start their services with the `ai-scans` profile (`COMPOSE_PROFILES=ai-scans` in `.env`), then an organization ADMIN turns AI scans on in organization settings and adds a model endpoint on the same card. Each organization uses only its own endpoints. Verify checks the values before saving, Test connection checks a saved endpoint again, and the service checks every endpoint every 10 minutes and before each scan.

An Ollama endpoint must serve at least 131,072 tokens of context. Build its model tag from this Modelfile (the measured configuration: Qwen4-35B-A3B with the measured sampling and seed). The scan sends no sampling settings of its own, so the Modelfile's values are the ones used, and the scan record notes that sampling came from the Modelfile:

```text
FROM qwen4:35b-a3b
PARAMETER num_ctx 131072
PARAMETER temperature 1.0
PARAMETER top_p 0.95
PARAMETER seed 4242
```

```bash
ollama create qwen4-35b-a3b-scan:128k -f Modelfile
```

Enter `qwen4-35b-a3b-scan:128k` as the endpoint's model. The start dialog labels an Ollama endpoint "measured" when its tag names `qwen4-35b-a3b`; any other model is "unmeasured".

Endpoint URLs on private, loopback or link-local addresses (cloud metadata included) are refused, by the API when saving or verifying and by the scan service on every connection, so an organization cannot reach internal services through a scan. An Ollama on the Docker host or your LAN needs its host listed in `.env`, then `docker compose up -d`:

```bash
AI_SCAN_ALLOWED_PRIVATE_HOSTS=192.168.1.20,ollama.lan
```

Entries are host names or IP addresses, comma-separated, matched against the host of the endpoint URL (without the port). For an Ollama on the Docker host, start it listening on the host's LAN address (`OLLAMA_HOST=0.0.0.0`), use `http://<that address>:11434` as the base URL and list that address. Only list hosts you run.

An Anthropic endpoint is hosted: before it is saved, and again when its kind, model or base URL changes, an organization ADMIN reads what is sent, to whom and for how long, and ticks that they are authorized to send the organization's source code to Anthropic. The consent is recorded with the ADMIN, time and text version, and each hosted scan pins it in its record. Withdrawing consent on the endpoint disables it and stops its active scans; it stops future sending but cannot recall code already sent, which stays under the provider's terms. CodeClarity's own copy in scan records expires after `AI_SCAN_RECORD_RETENTION_DAYS` (default 90), or at once when the scans are deleted. An ADMIN can also keep a project off hosted endpoints in its settings.

Scans wait in a queue until a scan service replica is free and their endpoint has room. An endpoint's **max concurrent scans** sets that room; Ollama endpoints with the same base URL share it, across organizations, at the smallest value among them. A scan waiting at a checkpoint frees its room; once answered, it queues again until there is room. A project runs one active scan (queued, running or waiting) at a time, and an organization `AI_SCAN_MAX_ACTIVE_PER_ORG` (default 2).

One replica pair (`service-ai-scan-1` and `ai-scan-tools-1`) runs one scan at a time. To run two scans at once, add a second pair in a `docker-compose.override.yaml` next to `docker-compose.yaml`: copy both services with `-2` names, give the copies their own `ai-scan-scratch-2` and `ai-scan-socket-2` volumes (declared under `volumes:`), point `service-ai-scan-2`'s `depends_on` at `ai-scan-tools-2`, keep the shared `ai-scan-records` volume, then set `AI_SCAN_REPLICAS=2` in `.env` and run `docker compose up -d`. Each worker logs a warning naming both numbers while `AI_SCAN_REPLICAS` differs from the workers listening on the step queue. Record downloads go through `service-ai-scan-1`, so keep that pair running.

## 🧩 Optional Components

Two components are off by default, so a small machine spends its memory on analyses. Each has a Compose profile that turns it on:

| Profile      | Runs                                                                           | Platform                    |
| ------------ | ------------------------------------------------------------------------------ | --------------------------- |
| `monitoring` | Prometheus, Grafana and the Postgres exporter (see [Monitoring](#-monitoring)) | amd64 and arm64             |
| `codeql`     | The CodeQL plugin, for analyzers that use CodeQL                               | x86_64 (`linux/amd64`) only |

To turn one or both on, list them in `.env`, then run `docker compose up -d`:

```bash
COMPOSE_PROFILES=monitoring,codeql
```

`docker compose --profile codeql up -d` does the same for one run, without changing `.env`.

> [!IMPORTANT]
> CodeQL is not supported on arm64, such as a Raspberry Pi. Leave the `codeql` profile off there: the image is only built for `linux/amd64`, and running it under emulation is not supported.

### Unavailable analyzers

An analyzer is shown as unavailable when a plugin it needs is not running, and starting an analysis with it is refused with the same reason, so nobody waits for a failure:

- **Unavailable (off on this instance):** the plugin belongs to an optional component that is not turned on, such as CodeQL. The reason names the component, for example "Needs CodeQL, which is off on this instance." Turn on its profile to make it available.
- **Temporarily unavailable:** a plugin that should run has stopped, for example because it crashed or is restarting. The reason names the plugin and says to try again shortly, for example "vuln-finder is temporarily down. Try again shortly." The API logs a warning naming the plugin (`docker compose logs api`), and the organization's analyzers list shows the same state. Once the plugin runs again, its analyzers are available with no other step.

Both are detected live, from whether a plugin is connected to its queue; there is no setting to keep in sync. If a plugin stops while an analysis is waiting on it, the dispatcher fails that analysis a few minutes later, naming the plugin, instead of leaving it to the 24 h recovery limit.

## 📈 Monitoring

Prometheus, Grafana and the Postgres exporter are an optional component, off by default so a small machine spends its memory on analyses. To turn them on, set this in `.env`, then run `docker compose up -d`:

```bash
COMPOSE_PROFILES=monitoring
```

Grafana is then at `https://<DOMAIN>:3001`, as user `admin` with the password printed by the command in [Secrets](#-secrets). While monitoring is off, that address answers `503` with a message saying how to turn it on.

Prometheus does not scrape CodeQL by default. With the `codeql` profile on, add `'plugin-codeql:8080'` to the `codeclarity-plugins` targets in `config/prometheus.yml`.

To turn monitoring off again, remove `COMPOSE_PROFILES=monitoring` and stop its containers; their data stays in its volumes:

```bash
docker compose --profile monitoring rm --stop --force prometheus grafana postgres_exporter
```

## 📏 Larger Instances

On a bigger machine, run several analyses at once and give Postgres more memory. This example is for an x86_64 host with 8 or more vCPUs and 32 GB of memory: 8 downloaders, 4 of each analysis plugin, Postgres with four times the default memory, and both optional components. Together its containers' memory limits add up to about 25 GiB.

Add this to `.env` (on arm64, leave out `codeql`):

```bash
COMPOSE_PROFILES=monitoring,codeql
PG_SHARED_BUFFERS=4GB
PG_EFFECTIVE_CACHE_SIZE=12GB
PG_WORK_MEM=32MB
```

Save this as `docker-compose.override.yaml` next to `docker-compose.yaml`. Compose reads both, and upgrading only replaces `docker-compose.yaml`, so the override stays:

```yaml
services:
  service-downloader:
    deploy:
      replicas: 8
  plugin-js-sbom:
    deploy:
      replicas: 4
  plugin-php-sbom:
    deploy:
      replicas: 4
  plugin-license-finder:
    deploy:
      replicas: 4
  plugin-vuln-finder:
    deploy:
      replicas: 4
  # Room for 4 GB of shared buffers plus the connections' work memory.
  db:
    deploy:
      resources:
        limits:
          memory: 8G
```

Then run `docker compose up -d`. To check the merged result first: `docker compose config`.

Keep `PG_SHARED_BUFFERS` at about half of the `db` memory limit, and `PG_MAX_CONNECTIONS` at 100 or more. More replicas do not need more Postgres connections: pgbouncer opens at most 80 and the rest wait for a free one.

## 📚 Knowledge Database

The knowledge database is restored from the `codeclarityce/knowledge-dump` image on first start, and `service-knowledge` keeps it current. It runs without an NVD API key, at NVD's lower rate; for faster updates, [request a key](https://nvd.nist.gov/developers/request-an-api-key), set `NVD_API_KEY` in `.env` and run `docker compose up -d`.

It updates every six hours. To update now, run `docker compose run --rm service-knowledge ./plugin -knowledge -action update` (`make knowledge-update` in a clone of this repository). Use `-action update-osv` (`make knowledge-update ACTION=update-osv`) to update only the OSV advisories. If a scheduled update is running, the command exits with an error; run it again once that update is done.

## 💾 Back Up and Restore

Back up the database and the `codeclarity_secrets` volume together, with the stack stopped: neither is of use without the other. Run these commands in the directory that holds `docker-compose.yaml` and `.env`.

> [!IMPORTANT]
> When you upgrade, back up **before** you replace `docker-compose.yaml` and change `.env`. The backup copies both, and a restore must bring back the release that wrote the data; with the new release's files it would migrate the restored database again.

**Back up**, into a new `backup` directory only you can read. It needs up to as much free space as the database takes. The commands stop at the first error:

```bash
(
  set -e
  set -- db_data_container secrets
  for volume in "$@"; do docker volume inspect "codeclarity_$volume" >/dev/null; done
  mkdir -m 700 backup
  cp docker-compose*.yaml .env backup/
  docker compose down
  for volume in "$@"; do
    docker run --rm -v "codeclarity_$volume:/data:ro" alpine:3.22 tar -C /data -czf - . >"backup/$volume.tar.gz"
  done
)
```

If it fails, remove the partial backup with `rm -rf backup`, run `docker compose up -d` to start the stack again, and fix the cause before you retry. If the error is that `backup` already exists, nothing was changed: that is an earlier backup, so move it away instead of removing it.

Check the backup before you rely on it. Both commands print the file they look for, and an error if it is missing:

```bash
tar -tzf backup/secrets.tar.gz ./.store/secrets_encryption_key
tar -tzf backup/db_data_container.tar.gz ./docker/PG_VERSION
```

Then start the stack again with `docker compose up -d`, or go on with the upgrade. Move `backup` to another machine and keep it as safe as a password: it holds every secret of the instance.

**Restore**, from the directory that holds `backup`. This replaces the current database and secrets, and puts back the Compose files and `.env` that belong to them. Every volume and archive is checked before anything is changed:

```bash
(
  set -e
  set -- db_data_container secrets
  tar -tzf backup/secrets.tar.gz ./.store/secrets_encryption_key
  tar -tzf backup/db_data_container.tar.gz ./docker/PG_VERSION
  for volume in "$@"; do
    docker volume inspect "codeclarity_$volume" >/dev/null
    tar -tzf "backup/$volume.tar.gz" ./ >/dev/null
  done
  docker compose down
  for volume in "$@"; do
    docker run --rm -i -v "codeclarity_$volume:/data" alpine:3.22 \
      sh -c 'find /data -mindepth 1 -delete && tar -C /data -xzf -' <"backup/$volume.tar.gz"
  done
  cp backup/docker-compose*.yaml backup/.env .
  docker compose up -d
)
```

- To restore only the secrets, for example after losing the encryption key, run the same commands with `set -- secrets` and without the `cp` line.
- On a new host, copy `backup/docker-compose*.yaml` and `backup/.env` into an empty directory and run `docker compose up -d` once, so that the volumes exist, then restore.
- The `codeclarity_projects` volume (downloaded sources and uploaded archives) and, with AI scans, `codeclarity_ai-scan-records` are not part of this backup. To include them, add `projects` and `ai-scan-records` to the `set --` line of both blocks.
- If you set `COMPOSE_PROJECT_NAME`, the volumes start with that name: replace `codeclarity_` with it in both blocks.

## 🔄 Upgrade and Maintain

- `docker compose up -d`: install, upgrade or start. Migrations run once, before the API and services start.
- Upgrade: [back up](#-back-up-and-restore), then replace `docker-compose.yaml` with the new release's, set `CODECLARITY_VERSION` in `.env` to that release, then `docker compose up -d`. Users, analyses and secrets are kept, and the new migrations run first. The stack does not start while `.env` names another release than the Compose file; the `version-check` job's log says which.
- Upgrading from an alpha to a beta: only the last alpha, `v0.0.32-alpha`, upgrades to a beta release. On an older alpha, first upgrade to `v0.0.32-alpha` and let its setup jobs finish, then upgrade to the beta. Otherwise the `migrate` job stops with an error and leaves that database as it was.
- Upgrading from a release where monitoring ran by default: monitoring is now off until you turn on its profile (see [Monitoring](#-monitoring)). Its containers keep running after the upgrade until you set the profile or remove them.
- Upgrading from a release before Postgres was tuned for 8 GB: Postgres now starts with 1 GB of shared buffers, a 3 GB cache size, 16 MB of work memory and at most 100 connections, in place of 128 MB of shared buffers and 200 connections. Settings are not migrated: on a bigger machine, raise them with the `PG_*` settings in `.env` and the `db` memory limit (see [Larger Instances](#-larger-instances)).
- Upgrading from a release that published port 3000: it is no longer published (nothing answered on it), so any firewall or forwarding rule for 3000 can go.
- Upgrading from a release where Caddy listed the app's routes: every app path now loads the app, so deep links such as `/tickets` and the ClickUp sign-in callback work, and unknown paths show the app's 404 page. `/api/*` and missing `/assets/*` files still return their own 404.
- Upgrading from a release with GitHub and GitLab sign-in settings: sign-in with GitHub or GitLab is gone (it never worked), so `GITHUB_AUTH_*` and `GITLAB_AUTH_*` in `.env` are unused and can go. GitHub and GitLab integrations, which use access tokens, are unchanged. A user who signed up with GitHub or GitLab signs in with a password once you set one: `docker compose run --rm api create-user --email <their email> --name "First Last" --password '...' --reset-password`.
- Upgrading from a release that accepted any GitLab instance URL: an integration on a private address, or on plain `http`, now fails with `IntegrationInstanceUrlNotAllowed` until its host is listed in `GITLAB_ALLOWED_PRIVATE_HOSTS` (see [Self-Hosted GitLab](#-self-hosted-gitlab)). GitLab instances on public `https` addresses, such as gitlab.com, need nothing.
- Upgrading from a release that kept sign-ins in the browser's storage: every user signs in once after the upgrade. The API now sets sign-ins as `Secure` cookies and refuses them on requests from other sites, so serve the app and `/api/*` from one HTTPS origin, as the shipped Caddyfile does. A proxy in front of Caddy must pass the browser's `Host` header through unchanged. Organization tokens are unchanged.
- Upgrading to a release that limits sign-ins per client address: if a proxy or load balancer runs in front of Caddy, set `TRUSTED_PROXIES` in `.env` before you upgrade (see [Behind a proxy](#behind-a-proxy)). Otherwise all its users share one limit, and one client can keep everyone from signing in. Without such a proxy, nothing changes.
- Upgrading to a release that encrypts integration secrets: **[back up the database and the `codeclarity_secrets` volume](#-back-up-and-restore) before you replace `docker-compose.yaml` and change `.env`, and keep the two together**. The `migrate` job encrypts the stored GitHub and GitLab tokens and the ClickUp, Jira and Linear credentials with the key in that volume, all or nothing. If it stops because the key is missing or invalid, nothing was changed: [restore the `codeclarity_secrets` volume](#-back-up-and-restore) and run `docker compose up -d` again.
  - An older release cannot read the encrypted values. To go back, [restore both](#-back-up-and-restore), not only the older Compose file.
  - Analyses started while the stack upgrades may fail to clone; start them again afterwards.
  - Backups made before the upgrade still hold the tokens in plain text: keep them as safe as the tokens, or replace the tokens after the upgrade.
- `docker compose down`: stop the stack. Data and secrets stay in their volumes.
- `docker compose logs -f <service>`: follow a service's logs.
- `docker compose pull`: download the images again.

> [!NOTE]
> With monitoring on, Grafana alerts on failed or stale knowledge sources. Alerts show in Grafana until you add a contact point there. If you override `KNOWLEDGE_STALE_AFTER_HOURS_*` on the API, change the thresholds in the `grafana-alerting` config in `docker-compose.yaml` to match.

> [!CAUTION]
> Your data is stored in Docker volumes and persists between restarts. [Back them up](#-back-up-and-restore), including `codeclarity_secrets`, before major updates.

## 🤝 Contributing

To contribute code or documentation, see the [development guide](https://github.com/CodeClarityCE/codeclarity-dev/blob/develop/CONTRIBUTING.md) for guidelines on how to do so.

## 🐛 Reporting Issues

Report a bug with the [bug report form](https://github.com/CodeClarityCE/codeclarity-dev/issues/new?template=bug_report.yml) and attach a support bundle. The instance never sends data anywhere on its own; the bundle is what tells us how it runs.

In the directory that holds `docker-compose.yaml` and `.env`, with the stack running:

```bash
sh support-bundle.sh
```

`support-bundle.sh` is attached to each [release](https://github.com/CodeClarityCE/deployment/releases), next to `docker-compose.yaml`; download the one of the release you run. In a clone of this repository, `make support-bundle` runs the same script. It prints the path of the archive it wrote, `codeclarity-support-<UTC time>.tar.gz`, readable only by you. To write it elsewhere, pass a directory: `sh support-bundle.sh /tmp` (or `make support-bundle OUT=/tmp`).

The archive holds:

- `versions.txt`: the release, the image of each service, Docker, Docker Compose and the host
- `containers.txt`: every container and its state
- `config.yaml`: the resolved Compose configuration (`docker compose config`, with `.env` applied)
- `logs/<service>.log`: each service's error lines of the last 24 hours, at most 200
- `error-reports.log`: the error reports the web app sent to the API in the last 24 hours, at most 200

Before anything is written, every secret in the `codeclarity_secrets` volume, every setting whose name holds `PASSWORD`, `SECRET`, `TOKEN`, `KEY`, `AUTH`, `CREDENTIAL`, `COOKIE` or `PRIVATE` (in `.env`, the environment and the configuration), private keys, and passwords in URLs are replaced by `[REDACTED]`. If a known secret is still found, no archive is written. Log lines can still name projects, repositories or users, so look the archive over before attaching it. `SUPPORT_BUNDLE_SINCE` (such as `72h`) and `SUPPORT_BUNDLE_LINES` change the window and the number of lines.

## 📄 License

This project is licensed under the AGPL-3.0-or-later license. You can find the full license details in the [LICENSE](./LICENSE) file.
