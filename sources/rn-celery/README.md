# Reportnet Celery worker

Consume vanilla RabbitMQ messages or Celery tasks.

Celery is an open source asynchronous task queue/job queue based on distributed message passing. It is focused on real-time operation, but supports scheduling as well.

This application allows you to run multiple Celery workers together with your custom **Python dependencies** by passing **requirements** and **constraints** via environment variables. It also has the ability to consume **vanilla AMQP messages** (i.e. **not** Celery tasks) based on [celery-message-consumer](https://pypi.org/project/celery-message-consumer/)

[See more](https://github.com/eea/eea.docker.celery)

## Configuration

### Global Settings

- `rabbitHost` - RabbitMQ hostname where from to consume messages
- `rabbitPort` - RabbitMQ port (default: 5672)
- `rabbitUser` - RabbitMQ client user name (required)
- `rabbitPass` - RabbitMQ client password (required)
- `rabbitNS` - RabbitMQ namespace (optional)
- `secrets` - Credentials of the Reportek deployments, `secrets.<deployment>.user` / `.pass`, used by the workers' `credentials`
- `trustedDomain` - The tasks send the credentials of `<deployment>` only over HTTPS to `<deployment>.<trustedDomain>` (default: `eionet.europa.eu`); a message about any other host is dropped
- `pingHosts` - The only hosts the ping task calls (default: `cr.eionet.europa.eu`); pings to any other service are dropped
- `timezone` - Time zone for the workers
- `requirements` - Extra Python packages the entrypoint installs from PyPI at every start, in the celery user's home (see more about [requirements.txt](https://pip.pypa.io/en/stable/user_guide/#requirements-files)); empty by default, the image already has celery, requests and redis
- `constraints` - Versions pins for `requirements` (see more about [constraints.txt](https://pip.pypa.io/en/stable/user_guide/#constraints-files))
- `maxRetries` - How many times a failed task or message is retried before it is given up, or archived for a message (default: 1000); the tasks read it as `MAX_RETRIES`. Archived messages are kept for 24 days, the default of celery-message-consumer
- `concurrency` - Worker processes per pod (default: 4); without it Celery starts one per CPU of the node, whatever the pod's limits
- `envVars` - Global environment variables for all workers
- `podAnnotations` - Pod annotations for all workers
- `podSecurityContext` - Pod security context
- `securityContext` - Container security context (see Pod security)
- `livenessProbe` / `readinessProbe` - Default probes: `celery inspect ping` of the pod's worker, through RabbitMQ; liveness restarts a worker after 10 minutes without an answer, so that a broker outage does not restart them all
- `nodeSelector` - Node selector rules
- `tolerations` - Pod tolerations
- `affinity` - Pod affinity rules

The chart keeps the broker URL and the deployments' credentials in the Secret
`<release fullname>-credentials`; `rabbitUser` and `rabbitPass` may contain any
character.

### Redis Settings

The result backend and the tasks' locks, served by Valkey (Redis-compatible).
Its data is disposable: no snapshots, an emptyDir volume.

- `redis.enabled` - Enable Redis support
- `redis.host` - Redis hostname
- `redis.create` - Create a Redis instance (if enabled)
- `redis.image` - Image (default: `valkey/valkey:7.2.16-alpine`)
- `redis.maxmemory` / `redis.maxmemoryPolicy` - Memory cap below the pod's limit (default: `384mb`, `volatile-lru`)
- `redis.resources` - Redis pod resource requirements
- `redis.podSecurityContext` / `redis.securityContext` - Runs as the image's user (999), all capabilities dropped, read-only root filesystem
- `redis.livenessProbe` / `redis.readinessProbe` - TCP probes

### Network policy

`networkPolicy.enabled` (default: true) renders two NetworkPolicies:

- Valkey: only the workers may connect (plus `networkPolicy.redisExtraFrom`), no egress.
- Workers: no ingress; egress to DNS, RabbitMQ (`rabbitPort` in `rabbitNS`, or the release namespace), Valkey, and any host on `networkPolicy.webPorts` (80, 443: the Reportek deployments, the Content Registry, PyPI when `requirements` is set), plus `networkPolicy.additionalEgress`.

### Pod security

The workers run as the image's `celery` user (500) with a read-only root
filesystem: the entrypoint writes `tasks.py` (and the user packages of
`requirements`) in the user's home, an emptyDir volume like `/tmp`. The
containers drop all capabilities, cannot gain privileges, and run under the
RuntimeDefault seccomp profile. The pods get no service account token.

The chart needs `eeacms/celery` 5.7-1.0 or later; older images start as root.

### Worker Settings

Workers can be defined in the `workers` list, where each worker can have:

- `name` - Worker name (required)
- `tasks` - Python code defining the tasks (inline)
- `tasksFile` - Path to Python file containing tasks (alternative to inline tasks)
- `replicas` - Number of worker replicas (default: 1)
- `requirements` - Worker-specific Python requirements (overrides global)
- `constraints` - Worker-specific Python constraints (overrides global)
- `maxRetries` - Worker-specific retry limit (overrides global)
- `concurrency` - Worker-specific number of processes (overrides global)
- `resources` - Worker-specific resource requirements
- `securityContext` - Worker-specific security context
- `affinity` - Worker-specific affinity rules
- `tolerations` - Worker-specific tolerations
- `envVars` - Additional environment variables
- `credentials` - Worker-specific platform credentials configuration
- `podDisruptionBudget` - PodDisruptionBudget configuration
- `terminationGracePeriodSeconds` - Grace period for pod termination (default: 30)
- `livenessProbe` - Container liveness probe configuration
- `readinessProbe` - Container readiness probe configuration
- `podAnnotations` - Pod annotations

## Examples

### Basic Worker Configuration

```yaml
workers:
  - name: ping-worker
    tasksFile: "tasks/ping_task.py"  # Using external task file
    replicas: 2
    envVars:
      - name: QUEUE
        value: "ping_queue"
    resources:
      requests:
        memory: "256Mi"
      limits:
        memory: "512Mi"

  - name: qa-worker
    # Inline task definition
    tasks: |
      @app.task
      def process_qa(data):
          print("Processing QA data: {}".format(data))
          return True
    replicas: 1
    maxRetries: 5
```

### Credentials Configuration

Credentials can be configured in two ways:

1. Using secrets in values.yaml:

```yaml
secrets:
  cdrdev:
    user: "testusername"
    pass: "testpassword"
  bdr-test:
    user: "testuser"
    pass: "testpass"

workers:
  - name: sync-worker
    tasksFile: "tasks/collections_sync_task.py"
    credentials:
      - envPrefix: "CDR"
        envName: "DEV"
        deployment: "cdrdev"
      - envPrefix: "BDR"
        envName: "TEST"
        deployment: "bdr-test"
```

This will create environment variables:
- CDR_DEV_USER and CDR_DEV_PASS for cdrdev credentials
- BDR_TEST_USER and BDR_TEST_PASS for bdr-test credentials

2. Using existing secrets:

```yaml
workers:
  - name: sync-worker
    envVars:
      - name: CDR_DEV_USER
        valueFrom:
          secretKeyRef:
            name: existing-secret
            key: cdr-username
      - name: CDR_DEV_PASS
        valueFrom:
          secretKeyRef:
            name: existing-secret
            key: cdr-password
```

## Releases

### Version 0.3.2 - 29 December 2026
- rn-celery: ask forwardState for JSON [Olimpiu Rob - [`134f9e262`](https://github.com/eea/helm-charts/commit/134f9e2623cc50237aefc4904b8cc5ee961c29d1)]

### Version 0.3.1 - 29 December 2026
- rn-celery: retry when Reportek answers with something that isn't its JSON [Olimpiu Rob - [`3cfe0f5d8`](https://github.com/eea/helm-charts/commit/3cfe0f5d8c445d188edfcadc44f27a1b48584e7a)]

### Version 0.3.0 - 07 December 2026
- Send deployment credentials only to their own hosts, limit pings to pingHosts, broker credentials in a Secret, non-root read-only workers on eeacms/celery 5.7-1.0 with capped concurrency, maxRetries reaching the tasks, Valkey 7.2.16, network policies [Olimpiu Rob - [`a340cd408`](https://github.com/eea/helm-charts/commit/a340cd40818b1f203b7826d79d6d74a9a58e4d00)]

### Version 0.3.0
- `rabbitUser` and `rabbitPass` are required; the broker URL is kept in a Secret
- The Secret is named after the release: `<release fullname>-credentials`
- Credentials are sent only over HTTPS to `<deployment>.<trustedDomain>`
- `eeacms/celery` 5.7-1.0 (Python 3.13, Celery 5.7), with requests and redis built in: no default `requirements`
- Workers run as non-root with a read-only root filesystem, all capabilities dropped, seccomp, no service account token
- Valkey 7.2.16 replaces redis:5, non-root, read-only root filesystem, no snapshots, memory capped
- NetworkPolicies for the workers and Valkey
- The ping task calls only the `pingHosts`
- `concurrency` caps the worker processes per pod (default: 4)
- `maxRetries` reaches the tasks (`MAX_RETRIES`); `archiveExpiry` removed: celery-message-consumer never read it
- `rabbitUser` and `rabbitPass` may contain spaces
- Default `celery inspect ping` probes; pods restart when their tasks or credentials change
- Fixed several workers with a podDisruptionBudget rendering as one document

### Version 0.2.3
- Added missing deployment in fwd_envelopes_task

### Version 0.2.2
- Fixed tasks redis port reading from env vars

### Version 0.2.1
- Added missing deployment in fwd_envelopes_task

### Version 0.2.0
- Added support for defining tasks in external Python files with `tasksFile`
- Enhanced documentation with examples

### Version 0.1.2
- Added support for multiple workers
- Added podDisruptionBudget
- Added terminationGracePeriodSeconds
- Refactored redis templates and values

### Version 0.1.1
- Fixed numeric values interpretation as strings

### Version 0.1.0
- Initial release
