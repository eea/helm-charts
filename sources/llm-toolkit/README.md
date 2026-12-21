# LLM Toolkit Helm Chart

A comprehensive Kubernetes Helm chart for deploying a complete LLM (Large Language Model) Toolkit with [Langfuse](https://langfuse.com) observability platform and [LiteLLM](https://github.com/BerriAI/litellm) proxy.

## Overview

This Helm chart deploys the following components:

- **Langfuse**: An open-source LLM engineering platform for prompt management, observability, and evaluation
- **LiteLLM** (optional): A unified API for various LLM providers with additional features like routing and load balancing
- **PostgreSQL**: Database for Langfuse and LiteLLM
- **ClickHouse**: Database for Langfuse analytics and event storage
- **Redis**: Cache for Langfuse and LiteLLM
- **MinIO**: Object storage for Langfuse event upload, media storage, and batch exports

## Prerequisites

- Kubernetes 1.19+
- Helm 3.2+
- PV provisioner support in the underlying infrastructure
- Approximately 4-8 GB of RAM available for the complete stack (depending on configuration)

## Installing the Chart

Add the repository (if not already added):
```bash
helm repo add eea https://eea.github.io/helm-charts
helm repo update
```

To install the chart with the release name `llm-toolkit`:
```bash
helm install llm-toolkit eea/llm-toolkit
```

## Configuration

The chart supports a wide range of configuration options. Some key parameters include:

### Timezone Settings

The chart uses a top-level `timezone` parameter for the main containers (defaults to Europe/Copenhagen). When changing this timezone, you must also explicitly set the timezone for each subchart:

```yaml
timezone: Europe/Copenhagen

# Also update timezone in subchart configurations:
postgresql:
  primary:
    extraEnvVars:
      - name: TZ
        value: "Europe/Copenhagen"

redis:
  master:
    extraEnvVars:
      - name: TZ
        value: "Europe/Copenhagen"

clickhouse:
  extraEnvVars:
    - name: TZ
      value: "Europe/Copenhagen"

minio:
  extraEnvVars:
    - name: TZ
      value: "Europe/Copenhagen"
```

### Langfuse Configuration

```yaml
langfuse:
  # Security settings
  salt:
    value: "your-salt-here"  # Used to hash API keys
  encryptionKey:
    value: "your-encryption-key-here"  # Must be 256 bits (64 chars in hex)
  nextauth:
    secret:
      value: "your-nextauth-secret-here"
    url: "https://your-langfuse-domain.com"

  # Optional Enterprise Edition license
  licenseKey:
    value: ""  # Leave empty for Community Edition

  # Feature flags
  features:
    signUpDisabled: false
    telemetryEnabled: true
    experimentalFeaturesEnabled: false

  # Default resource settings
  resources:
    requests:
      cpu: 100m
      memory: 256Mi
    limits:
      cpu: 500m
      memory: 512Mi
```

### LiteLLM Configuration

LiteLLM is disabled by default. To enable it:

```yaml
litellm:
  enabled: true
  masterKey: "your-secure-master-key"
  # Langfuse credentials for LiteLLM are managed in the LiteLLM database (UI), not via this chart

  # Default resource settings
  resources:
    requests:
      cpu: 100m
      memory: 128Mi
    limits:
      cpu: 500m
      memory: 512Mi

  # Optional LiteLLM settings rendered into the LiteLLM config (litellm_settings).
  # Recommended EEA split (verified on 01dev, LiteLLM v1.104.2): Langfuse
  # routing + credentials live in the LiteLLM UI / database (global under
  # Settings, per-team under team settings -> Logging Integrations ->
  # "Langfuse OTEL" with that team's project keys); only the two settings
  # with no UI surface (up to v1.109.1) go in the chart config:
  # langfuse:
  #   defaultTags:
  #     - user_api_key_alias
  #     - user_api_key_team_alias
  #     - user_api_key_user_id
  # keyAliasPattern: "^[a-z0-9]+(-[a-z0-9]+){1,3}$"
  #
  # Do not set langfuse.callback while the keys only exist in the database:
  # a config-file callback is initialized before the database env vars load
  # and exports with HTTP 401. Supply the keys via env: (secretKeyRef) if
  # the callback must live in the config.
  #
  # litellmSettings is a raw escape hatch merged on top of the structured values
  # (raw wins on key conflicts); os.environ/... references resolve from the
  # container env, which can be extended via env:
  # env:
  #   - name: SOME_KEY
  #     valueFrom:
  #       secretKeyRef:
  #         name: my-litellm-extra
  #         key: some-key

  # Optional LLM Guard plugin for content filtering
  llmGuardPlugin:
    enabled: false

  # Health check paths
  livenessProbe:
    httpGet:
      path: /health/liveliness
      port: http
  readinessProbe:
    httpGet:
      path: /health/readiness
      port: http
```

### Database Configurations

You can either deploy the databases as part of the chart or use external databases:

```yaml
postgresql:
  deploy: true  # Set to false to use external PostgreSQL
  port: 5432
  host: ""  # External host (when deploy is false)
  maxConnections: 200  # Raises PostgreSQL max_connections for the bundled database
  args: "?connection_limit=20&pool_timeout=20"  # Optional client-side pool tuning
  auth:
    username: postgres
    password: "secure-password"
    database: postgres_langfuse

clickhouse:
  deploy: true  # Set to false to use external ClickHouse

redis:
  deploy: true  # Set to false to use external Redis
  auth:
    username: "default"
    database: 0
    password: "secure-password"

minio:
  deploy: true  # Set to false to use external S3-compatible storage
```

### Media Upload Configuration

You can configure the MaxIO media upload settings:

```yaml
minio:
  mediaUpload:
    enabled: true
    maxContentLength: 1000000000  # 1GB max file size
    downloadUrlExpirySeconds: 3600  # URLs expire after 1 hour
```

## Resource Requirements

By default, the chart deploys with minimal resource requirements suitable for testing. For production use, you should increase the resources:

```yaml
langfuse:
  resources:
    requests:
      cpu: 500m
      memory: 512Mi
    limits:
      cpu: 2000m
      memory: 1Gi

postgresql:
  primary:
    resources:
      requests:
        memory: 1Gi
        cpu: 1
      limits:
        memory: 2Gi

clickhouse:
  resourcesPreset: 2xlarge  # Adjust based on expected load
```

If you are seeing PostgreSQL saturation, set both the server-side limit and the application-side pool size deliberately. `connection refused` can also indicate the PostgreSQL pod is restarting or not yet ready, so check pod health alongside any connection-limit changes.

## Persistence

The chart configures persistent storage for the databases and MinIO. Default values are 11Gi, but you may want to customize the storage size for production:

```yaml
postgresql:
  primary:
    persistence:
      size: 20Gi

redis:
  master:
    persistence:
      size: 10Gi

clickhouse:
  persistence:
    size: 50Gi

minio:
  persistence:
    size: 50Gi
```

## Networking

To expose the services, you can configure Ingress for both Langfuse and LiteLLM:

```yaml
langfuse:
  ingress:
    enabled: true
    className: nginx
    hosts:
      - host: langfuse.your-domain.com
        paths:
          - path: /
            pathType: ImplementationSpecific

litellm:
  ingress:
    enabled: true
    className: nginx
    hosts:
      - host: litellm.your-domain.com
        paths:
          - path: /
            pathType: Prefix
```

### AI Gateway (API-only) ingress

An optional second ingress exposes only the LLM inference paths on a dedicated host.
Everything not explicitly listed returns 404 (admin UI, `/key/*`, `/v1/model/info`, ...):

```yaml
litellm:
  aigatewayIngress:
    enabled: true
    className: nginx
    host: aigateway.your-domain.com
    annotations:
      nginx.ingress.kubernetes.io/proxy-body-size: 10m
      nginx.ingress.kubernetes.io/proxy-read-timeout: "300"
      nginx.ingress.kubernetes.io/proxy-send-timeout: "300"
      nginx.ingress.kubernetes.io/whitelist-source-range: 10.0.0.0/8
    paths:
      - path: /v1/chat/completions
        pathType: Exact
      - path: /v1/completions
        pathType: Exact
      - path: /v1/messages
        pathType: Exact
      - path: /v1/messages/count_tokens
        pathType: Exact
      - path: /v1/models
        pathType: Prefix
      - path: /v1/responses
        pathType: Prefix
      - path: /v1/embeddings
        pathType: Exact
      - path: /v1/rerank
        pathType: Exact
      - path: /v1/moderations
        pathType: Exact
      - path: /v1/ocr
        pathType: Exact
      - path: /v1/audio/speech
        pathType: Exact
      - path: /v1/audio/transcriptions
        pathType: Exact
      - path: /v1/images/generations
        pathType: Exact
      - path: /v1/images/edits
        pathType: Exact
      - path: /v1/batches
        pathType: Prefix
      - path: /v1/files
        pathType: Prefix
      - path: /v1/model/info
        pathType: Exact
      - path: /v1/model/deprecations
        pathType: Exact
      - path: /health
        pathType: Exact
      - path: /health/liveliness
        pathType: Exact
      - path: /health/liveness
        pathType: Exact
      - path: /health/readiness
        pathType: Exact
    tls:
      - hosts:
          - aigateway.your-domain.com
```

## Uninstalling the Chart

To uninstall/delete the `llm-toolkit` deployment:

```bash
helm delete llm-toolkit
```

## Releases

### Version 0.5.9 - 18 December 2026
- LiteLLM image pinned to the 1.108 LTS line: v1.112.1 -> v1.108.33 (LTS patch; no DB migrations; the eeacms/llmguard-plugin custom code guardrails are source-compatible with v1.108.33 — verified against the tagged source)

### Version 0.5.8 - 3 December 2026
- LiteLLM image upgraded from v1.104.2 to v1.112.1 (latest stable)

### Version 0.5.7 - 26 November 2026
- LiteLLM now starts with `--timeout_worker_healthcheck` (new value `litellm.workerHealthcheckTimeout`, default `90`): uvicorn 0.51 SIGKILLs a worker that does not answer its startup health-check ping within `timeout_worker_healthcheck` (5s default), but a spawned worker only answers after it has fully re-imported the LiteLLM app, which exceeds 5s on cold/slow nodes, so every worker died in a silent crash loop at `num_workers > 1`

### Version 0.5.6 - 12 November 2026
- Docs: corrected the recommended EEA LiteLLM split (verified on 01dev) — Langfuse routing and credentials are configured in the LiteLLM UI (stored in its database, per-team via team settings -> Logging Integrations -> "Langfuse OTEL"); the chart config carries only `litellm.langfuse.defaultTags` and `litellm.keyAliasPattern`, the two settings with no UI surface (verified absent from the LiteLLM UI up to v1.109.1)
- Docs: warned that a config-file `callbacks` entry is initialized before the database env vars load, so it exports with HTTP 401 unless the Langfuse keys are supplied in the container env via `litellm.env`
- Docs: noted that v1.104.2 enforces `keyAliasPattern` on `/key/generate` and `/key/update` without `enableKeyAliasFormatValidation` (verified on 01dev)

### Version 0.5.5 - 11 November 2026
- LiteLLM pods now roll automatically when their config changes: the pod template carries a `checksum/litellm-config` annotation computed from the rendered `llmguard_config.yaml`, so any change to `litellmSettings`, the langfuse/key-alias settings, models or the LLM Guard plugin triggers a rolling restart (previously the configmap changed but the running proxy kept the old config until a manual restart)

### Version 0.5.4 - 10 November 2026
- Added structured LiteLLM settings (all blank by default): `litellm.langfuse.callback`, `litellm.langfuse.defaultTags`, `litellm.keyAliasPattern`, `litellm.enableKeyAliasFormatValidation`, rendered into `litellm_settings` per the EEA LiteLLM naming convention; `litellm.litellmSettings` remains as a raw `litellm_settings` escape hatch, and `litellm.env` adds extra container env vars (e.g. keys referenced via `os.environ/...`)
- Added Helm questions for the new LiteLLM values; `litellm.langfuse.defaultTags` also accepts a comma-separated string
- Removed the unused `*-litellm-langfuse` secret and the `litellm.langfusePublicKey`/`litellm.langfuseSecretKey` values; LiteLLM Langfuse credentials are managed in the LiteLLM database (UI), not via this chart
- Guarded the `*-litellm-db` secret and the `*-litellm-postgres-init` configmap behind `litellm.enabled` so they are not rendered when LiteLLM is disabled

### Version 0.5.3 - 20 October 2026
- Fixed LiteLLM Redis wiring env names (`LITELLM_REDIS_*` -> `REDIS_*`), matching how LiteLLM v1.104.x reads its Redis connection from the environment

### Version 0.5.2 - 20 October 2026
- Added optional Redis wiring for LiteLLM (`litellm.redis`) so rate limits, budgets and router state are shared across workers

### Version 0.4.0 - 01 October 2026
- Added optional AI Gateway (API-only) ingress for LiteLLM (`litellm.aigatewayIngress`) exposing exact inference paths on a dedicated host

### Version 0.3.2 - 06 July 2026
- Upgraded appVersion to 3.205.1 and LiteLLM to v1.91.0; lowered default numWorkers to 4 [Silviu - [`bc391bf0`](https://github.com/eea/helm-charts/commit/bc391bf00c75ba09374a855364ec60fd118ea768)]

### Version 0.3.1 - 18 May 2026
- litellm: replace args with command to avoid security profile violations while keeping num_workers configurable [Silviu - [`b6f4f4b6`](https://github.com/eea/helm-charts/commit/b6f4f4b66937e7aadd9cc1192666c33ddc081d1a)]

### Version 0.3.0 - 05 March 2026
- Updated LiteLLM to v1.81.14-stable; made `--num_workers` configurable (default 6); added MinIO export ingress for `/langfuse/exports/` [Silviu - [`a3b7205f`](https://github.com/eea/helm-charts/commit/a3b7205f0af82ad5e744536c73a9f0a218259875)].

### Version 0.2.5 - 07 November 2025
- Updated appVersion to 3.127.0 and litellm to v1.79.0-stable [Olimpiu Rob - [`ba49371d`](https://github.com/eea/helm-charts/commit/ba49371d6456e07205a6381576da682d64a84a58)] 

### Version 0.2.4 - 28 October 2025
- Updated litellm to v1.78.5-stable [Olimpiu Rob - [`00822b19`](https://github.com/eea/helm-charts/commit/00822b1976b7182bb252163415aaed1f163eaef4)]

### Version 0.2.3 - 24 September 2025
- Added LANGFUSE_S3_BATCH_EXPORT_EXTERNAL_ENDPOINT environment variable [Olimpiu Rob - [`a050d35a`](https://github.com/eea/helm-charts/commit/a050d35a1d3951e2e317d1f621fa245e646613dc)]

### Version 0.2.2
- Added missing TZ to litellm.

### Version 0.2.1
- Updated livenessProbe for litellm.

### Version 0.2.0
- Switched to bitnamilegacy repository and added additional LiteLLM env variables as well as changed the arguments for litellm.

### Version 0.1.9
- Updated appVersion to v3.95.2 and liteLLM to v1.74.9-stable.

### Version 0.1.8
- Updated LiteLLM to v1.72.6-stable and increased it's memory limits.

### Version 0.1.7
- Updated appVersion to 3.72.1.

### Version 0.1.6
- Allow defining externalTrafficPolicy for litellm.

### Version 0.1.5
- Updated grouping in `questions.yaml`.

### Version 0.1.4
- Removed externalTrafficPolicy from default values.

### Version 0.1.3
- Updated `questions.yaml`.

### Version 0.1.2
- Ingress fixes in `questions.yaml`.

### Version 0.1.1
- Updated questions.yaml.

### Version 0.1.0
- Initial release.
