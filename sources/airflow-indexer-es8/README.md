## Releases

### Version 0.2.2 - 11 December 2026
- Airflow 3.4.0 runtime fixes found in 01dev validation. (1) Add an `airflow-dag-processor` deployment (`airflowDagProcessor.*`): in 3.4 DAG parsing is a standalone process and the scheduler no longer parses DAG files, so without it no DAG is ever registered or scheduled. (2) Set `AIRFLOW__CORE__AUTH_MANAGER` to the FAB auth manager on all Airflow workloads — the 3.4 base image defaults to `SimpleAuthManager`, under which the `airflow users create` CLI (FAB) fails and the WWW/admin user is never created, breaking web login. (3) Add `PYTHONPATH=/custom_config/dags` to the scheduler, worker, webserver and dag-processor — 3.4 no longer adds the dags folder to `sys.path`, so `import lib` in the crawler DAGs failed. (4) Rename `AIRFLOW__CORE__SQL_ALCHEMY_CONN` to `AIRFLOW__DATABASE__SQL_ALCHEMY_CONN` (moved in 3.x). Refs [#311198](https://taskman.eionet.europa.eu/issues/311198)

### Version 0.2.1 - 11 December 2026
- Point the Airflow workloads (init, worker, scheduler, webserver, flower) at the new `eeacms/airflow:3.4.0` image (Apache Airflow 3.4.0, Python 3.13, non-root, ES8-compatible deps) built from eea/eea.docker.airflow at tag `airflow-3.4.0`; `0.1.4` still ran Airflow 2.4.1. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198)

### Version 0.2.0 - 11 December 2026
- Container hardening for all workloads (non-root, seccompProfile RuntimeDefault, drop ALL capabilities, readOnlyRootFilesystem + emptyDir, postgres chown init container and fsGroup 999); Airflow 3.4.0 support (`_AIRFLOW_DB_MIGRATE`, removed deprecated `AIRFLOW__API__AUTH_BACKEND`, credentials moved from plain env to the `airflow-secrets` Secret via `airflowSecrets.*` / `existingSecretName`); headless-chrome-api 0.1.16 → 0.1.17 (HTTP server bound to 0.0.0.0 in the image); ide busybox init pinned to 1.36.1 (was `latest`). Refs [#311198](https://taskman.eionet.europa.eu/issues/311198)

### Version 0.1.4 - 09 December 2026
- Fix headless-chrome-restart CronJob name length (release-name only, 43 chars) — the `<release>-<chart>` prefix exceeded the 52-char CronJob name limit. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198) [Silviu - [`caca5c76b`](https://github.com/eea/helm-charts/commit/caca5c76b)]

### Version 0.1.3 - 09 December 2026
- Make the eea-crawler-config pre-upgrade hook optional (`eeaCrawlerConfig.enabled`, default true) so upgrades succeed on clusters without github.com egress (01prod), where the crawler config PVC is maintained manually. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198) [Silviu - [`901eed122`](https://github.com/eea/helm-charts/commit/901eed122)]

### Version 0.1.2 - 09 December 2026
- Fix headless-chrome wedge and ide code-server drift. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198) [Silviu - [`3e7a466ab`](https://github.com/eea/helm-charts/commit/3e7a466ab74ebface7b1b93db482c8ad9904e0a5)]

### Version 0.1.1 - 21 August 2026
- 0.0.6 [GhitaB - [`c667f9a8`](https://github.com/eea/helm-charts/commit/c667f9a8dc5d2db1d6bdd8b0d877108cc34d7cfd)]

