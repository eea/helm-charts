## Releases

### Version 0.2.12 - 16 December 2026
- Raise the `airflow-dag-processor` memory limit from 2Gi (request 1Gi) to 8Gi (request 4Gi), in line with the scheduler (8Gi/4Gi). On 01prod the 2Gi limit made the container exit 137 (SIGKILL of the whole pod cgroup) within ~1-2s of start, in the entrypoint's DB connection check, crash-looping on every node it was scheduled to; the same image/command with 8Gi/4Gi starts and stays up (verified live on 01prod before cutting this release). Found during the 0.2.11 rollout on 01prod. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198)

### Version 0.2.11 - 16 December 2026
- Fix Airflow 3 task execution failing with `Could not reach the Execution API server ... server=http://localhost:8080/execution/ error=[Errno 111] Connection refused` (first seen on 01prod 2026-12-16 when a task actually ran). Two gaps: (1) the chart never set `AIRFLOW__CORE__EXECUTION_API_SERVER_URL` — the Airflow 3 task runner defaults to `localhost:8080`, valid only in a single-container setup (the crawler repo's reference docker-compose sets it explicitly on every service); it is now set to `http://<release>-<chart>-airflow-webserver:8080/execution/` on the scheduler, worker, dag-processor and webserver deployments. (2) the per-workload egress NetworkPolicies had no airflow → webserver 8080 rule, so even the correct service URL was dropped (timeout); added egress from `airflow-scheduler`/`airflow-worker`/`airflow-dag-processor` to the `airflow-webserver` pod 8080. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198)

### Version 0.2.10 - 15 December 2026
- Backport to main the logstash changes that shipped in 0.2.7/0.2.8 (deployed to 01prod from the `release/airflow-indexer-es8-0.2.8` branch) but were never merged: logstash image `eeacms/logstash:v0.0.3` → `8.19.26-ro` (read-only-rootfs-safe entrypoint, runtime config assembled in /tmp via `--path.settings`; v0.0.3's `rm`/`ln -s` fails under `readOnlyRootFilesystem`) and logstash egress to rabbitmq 5672 in the per-workload egress NetworkPolicies (the `search_queue` consumer). 0.2.9 was cut before the merge and lacks these — deploying 0.2.9 to 01prod would have regressed logstash to 7.16.1 and dropped the 5672 rule. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198)

### Version 0.2.9 - 15 December 2026
- The eea-crawler-config pre-upgrade hook no longer git-clones the crawler repo from github.com (needs github egress; disabled on 01prod since 0.1.4). It now copies the crawler code baked into the eeacms/eea-crawler image (/custom_config) onto the config PVC, so DAG code updates are: build image + bump eeaCrawlerConfig.image.tag + helm upgrade, no egress. Default tag 0.0.7. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198) [Silviu Panaite - [`d208764cf`](https://github.com/eea/helm-charts/commit/d208764cf3c275b84562c11de33022cbc8dd4713)]

### Version 0.2.8 - 14 December 2026
- Allow logstash egress to rabbitmq 5672 in the per-workload egress NetworkPolicies: the 0.2.7 logstash 8.19.26 rollout started `search_pipeline`, whose rabbitmq `search_queue` input then failed with `Connection timed out` (rabbitmq 5672 was only allowed for airflow-worker and flower). The consumer path had never run under the 0.2.3+ policies, so the gap was invisible before. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198)

### Version 0.2.7 - 14 December 2026
- Upgrade Logstash from 7.16.1 (`eeacms/logstash:v0.0.3`) to 8.19.26 with a read-only-rootfs-safe entrypoint (`eeacms/logstash:8.19.26-ro`, built from eea/eea.docker.logstash branch `8.19.26-ro`, [PR #2](https://github.com/eea/eea.docker.logstash/pull/2)). The old entrypoint linked the PVC config into `/usr/share/logstash` with `rm`/`ln -s`, which fails under `readOnlyRootFilesystem: true` (0.2.0+), so logstash ran with the image-default config (pipeline `main`, `elasticsearch:9200`): 924 licensereader errors in ~4h on 01prod and the rabbitmq `search_queue` consumer down. The new entrypoint assembles the runtime config in `/tmp` (emptyDir) and passes it via `--path.settings`, never writing the image filesystem. Verified in-cluster with the chart's exact securityContext before deployment. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198)

### Version 0.2.6 - 14 December 2026
- Fix secret-backed env vars rendered without their `valueFrom:` wrapper: the `secretKeyRef` for `AIRFLOW__CORE__FERNET_KEY` (scheduler, worker, webserver, dag-processor, flower, airflow-init job), `_AIRFLOW_WWW_USER_PASSWORD` (airflow-init job) and `AIRFLOW_VAR_SDI_AUTH` (worker) was nested directly under the env entry, an invalid position the API server prunes (with `unknown field ...secretKeyRef` warnings), leaving the vars empty at runtime. Symptoms on 01prod: the airflow-init job failed with "Airflow Admin password not set via _AIRFLOW_WWW_USER_PASSWORD" after a successful DB migration, and all Airflow components ran without a Fernet key. Found during the 01prod 0.2.5 rollout. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198)

### Version 0.2.5 - 14 December 2026
- Fix the `airflow-init` job's `wait-for-postgres` init container: pass `-U airflow` to `pg_isready`. The 0.2.4 pod securityContext runs the job as `runAsUser: 50000`, which has no entry in the postgres image's `/etc/passwd`; without an explicit user, libpq's `pg_fe_getauthname()` fails to resolve the local username and `pg_isready` reports `no attempt` forever, so the init job (and therefore the Airflow 2→3 DB migration) never runs. Found during the 01prod 0.2.4 rollout. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198)

### Version 0.2.4 - 11 December 2026
- Pod Security strict-matrix hardening, second wave. (1) Airflow workloads (scheduler, worker, webserver, dag-processor, flower) get `readOnlyRootFilesystem: true` + `/tmp` emptyDir. (2) Pod securityContext now carries the full non-zero `runAsNonRoot`/`runAsUser`/`runAsGroup`/`fsGroup` on postgres (999) and rabbitmq (999), and headless-chrome-api and ide move to pod-level `runAsUser`/`runAsGroup`/`fsGroup` 1000 (ide drops `fsGroup: 0` + `supplementalGroups: [0]`). (3) The root chown init containers (postgres, rabbitmq, ide) are now opt-in via `postgres.chownInit.enabled` / `rabbitmq.chownInit.enabled` / `ide.chownInit.enabled` (default `true`): disable them once the PVC data is already owned by the workload user, e.g. on 01dev. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198)

### Version 0.2.3 - 11 December 2026
- Pod Security strict-matrix hardening: (1) `automountServiceAccountToken: false` on all 11 workloads (none of them needs the k8s API). (2) Airflow workloads (scheduler, worker, webserver, dag-processor, flower) pod `runAsGroup`/`fsGroup` 0 → 50000 (fully non-zero pod securityContext). (3) Egress-scoped NetworkPolicies per workload: DNS scoped to `kube-system`, postgres 5432 / redis 6379 / rabbitmq 5672 / elasticsearch 9200 (es-master+es-data) and worker → headless-chrome-api pod 3000 as explicit destination rules; documented exceptions: headless-chrome-api keeps 443-anywhere (the crawler fetches arbitrary public URLs) and ide gets no marketplace egress. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198)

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

