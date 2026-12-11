# Plone-postgres

Postgres for plone Apps.

## External PostgreSQL Service and Backup CronJobs

When connecting to an external managed PostgreSQL cluster (instead of the in-cluster StatefulSet), declare `postgresExternalService` explicitly so the ExternalName `Service` stays independent of the backup workload lifecycle.

To replace the legacy `admin` Deployment (which runs an in-container cron daemon as root) with non-root Kubernetes `CronJob` workloads, disable `admin` and configure `backupCronJobs`:

```yaml
postgres:
  enabled: false

postgresExternalService:
  enabled: true
  serviceName: postgres-external
  link: postgres.example.internal

admin:
  enabled: false

backupCronJobs:
  enabled: true
  existingSecret: pg-backup-credentials
  storage:
    size: 500Gi
    storageClassName: efs
    accessMode: ReadWriteMany
  jobs:
    primary:
      database: app
      schedule: "0 1 * * *"
      outputFile: /backup/app.gz
      rotate: true
    staging:
      database: staging
      schedule: "0 20 * * *"
      outputFile: /backup/staging.gz
      rotate: true
```

Each entry under `backupCronJobs.jobs` creates a separate `batch/v1` `CronJob` that runs `pg_dump` as uid `999` with a read-only root filesystem, writes atomically to a temp file before rotating, and mounts the `postgresql-backup` PVC (annotated with `helm.sh/resource-policy: keep`).

## Releases

### Version 1.3.0 - 11 December 2026
- Add non-root backup CronJobs, Secrets, and security hardening [Alin Voinea - [`bcff8694a`](https://github.com/eea/helm-charts/commit/bcff8694aa42c45d9348ecbce3a1b9728edde47b)]

### Version 1.2.3 - 11 December 2026
- add postgres.command and postgres.args, and document why the default startup budget is not enough. the image entrypoint runs as root and chowns the whole PGDATA before starting; measured on a 185 GB NFS-backed data directory that scan takes about three minutes, while the chart's startupProbe budget is 85 seconds. in production the scan child was killed with signal 9 well before either limit and the container exited 137 in a crash loop, on both 17.5-1 and 17.12-1. running the upstream entrypoint as the postgres user skips that pass and postgres starts in about a second. defaults leave command empty, so nothing changes for existing deployments [Tiberiu Ichim - [`d7b905a19`](https://github.com/eea/helm-charts/commit/d7b905a19ae5bdacc4698782911c75100638c3d7)]

### Version 1.2.2 - 11 December 2026
- questions.yaml only, no template changed. The image.tag enum did not offer 17.5-1, so an upgrade form could not represent what a live release actually runs and an empty value falls back to appVersion (14.25-3) - a silent major downgrade onto an existing data directory, which postgres refuses to open. Added 17.5-1 and 17.11-1, documented the fallback and the downgrade hazard, fixed two show_if conditions written without =true, declared memcached.serviceName in values.yaml so the form and values agree. Note: 1.2.1 was republished with this content by mistake (the shell release script did not bump); 1.2.2 is the first artifact carrying it [Tiberiu Ichim - [`009665f45`](https://github.com/eea/helm-charts/commit/009665f45a3f22991960b782cce48020a285cd9d)]

### Version 1.2.1 - 26 November 2026
- Use correct version [valentinab25 - [`e7e973ff9`](https://github.com/eea/helm-charts/commit/e7e973ff945a5a8a84666a7643662559863d405b)]

### Version 1.2.0 - 26 November 2026
- Upgrade postgres version, remove default cron scripts [valentinab25 - [`8bc1df1a9`](https://github.com/eea/helm-charts/commit/8bc1df1a9cd6c2e9fd474f2a5854547b966b32d1)]

### Version 1.1.8 - 29 October 2026
- fix default securityEnabled bug [valentinab25 - [`2503ed06a`](https://github.com/eea/helm-charts/commit/2503ed06a7e097c7c3ad6ac7c5eeeb7947b3a74d)]

### Version 1.1.7 - 28 October 2026
- raise memcached memory limit to 3Gi for OS/buffer headroom [Claudia Ifrim - [`ad2333e05`](https://github.com/eea/helm-charts/commit/ad2333e0576ccc962ebbfb80a25919639b7d43b3)]

### Version 1.1.6 - 06 October 2026
- fix loadbalancer configuration [valentinab25 - [`5a58c3cc`](https://github.com/eea/helm-charts/commit/5a58c3cccf7ecb2cfb3f98bf0c0e28050b5e32e3)]

### Version 1.1.5 - 07 September 2026
- Add memcached netsecpol, question for servicename [valentinab25 - [`4b734c51`](https://github.com/eea/helm-charts/commit/4b734c51060d76329132a4d204d5d761096dc6c7)]

### Version 1.1.4 - 07 September 2026
- Add question for service name [valentinab25 - [`5efdf6d2`](https://github.com/eea/helm-charts/commit/5efdf6d2efab2e4f6b35a23b6c195fbb02a62bc6)]

### Version 1.1.3 - 07 September 2026
- Add more security options [valentinab25 - [`03e712f9`](https://github.com/eea/helm-charts/commit/03e712f94c9f461a4fa15eb63c825412118b7182)]

### Version 1.1.2 - 07 September 2026
- fix default security [valentinab25 - [`ba508ab6`](https://github.com/eea/helm-charts/commit/ba508ab6c13a5b3c0698f6691ecda059f94dd578)]

### Version 1.1.1 - 07 September 2026
- Fix default variable [valentinab25 - [`67594885`](https://github.com/eea/helm-charts/commit/67594885896b03777bb9e408dd37eec7e49dd7e0)]

### Version 1.1.0 - 07 September 2026
- Upgrade versions of postgres [valentinab25 - [`67588a58`](https://github.com/eea/helm-charts/commit/67588a58b13f03df49084fed494d930ac7f33686)]

### Version 1.0.15 - 01 September 2026
- Fix spacing [valentinab25 - [`5f247aff`](https://github.com/eea/helm-charts/commit/5f247affcf2122462975b2eba3d9cf99c048fc68)]

### Version 1.0.14 - 01 September 2026
- fix spacing [valentinab25 - [`be3a898a`](https://github.com/eea/helm-charts/commit/be3a898a83f9622cd3ded984191773243461012f)]

### Version 1.0.13 - 01 September 2026
- Add external service [valentinab25 - [`b59dbadc`](https://github.com/eea/helm-charts/commit/b59dbadcc029ed7b1c3df93d3c19a3673e94440d)]

### Version 1.0.10 - 18 September 2025
- Cleanup unused postgres-admin.yaml [Alin Voinea - [`55acc49d`](https://github.com/eea/helm-charts/commit/55acc49d9bdd304296b3662617b5e02ed7ddee40)]

### Version 1.0.9 - 17 September 2025
- Update new versions of postgres [valentinab25 - [`40f3d71b`](https://github.com/eea/helm-charts/commit/40f3d71b1beaefa2072c14e8e973016eb4eed7b5)]

### Version 1.0.8 - 25 August 2025
- Mount postgresql-backup to /backup [Alin Voinea - [`b56532d5`](https://github.com/eea/helm-charts/commit/b56532d5f96661a6a96a6d25140dbae692187956)]

### Version 1.0.7 - 25 August 2025
- Mount admin volume [valentinab25 - [`b6de5923`](https://github.com/eea/helm-charts/commit/b6de59238a01b5f3d89b53ea7729b77b7e17f0ba)]

### Version 1.0.6 - 25 August 2025
- Set postgresql-backup as name for admin volume [valentinab25 - [`6940d874`](https://github.com/eea/helm-charts/commit/6940d8749e39a3b03b0b760e6cc5444541ab55ea)]

### Version 1.0.5 - 22 August 2025
- Add serviceName [valentinab25 - [`19e5bc6d`](https://github.com/eea/helm-charts/commit/19e5bc6db1f23e1b1c5c67a410cabe53ba1ee573)]

### Version 1.0.4 - 22 August 2025
- fix resources [valentinab25 - [`34776523`](https://github.com/eea/helm-charts/commit/34776523793d1e808c884d2f02c667152c53264d)]

### Version 1.0.3 - 22 August 2025
- Fix variable name [valentinab25 - [`0cf16495`](https://github.com/eea/helm-charts/commit/0cf16495ce31008c1a705166249ea0a2d59aa545)]

### Version 1.0.2 - 22 August 2025
- Add admin to external postgres with storage [valentinab25 - [`fffe33d2`](https://github.com/eea/helm-charts/commit/fffe33d25b32d158a5cca392a9737e90418fac6e)]


### Version 1.0.1
- Add questions, simplify names.

### Version 1.0.0
- First production release of sqlservice.
