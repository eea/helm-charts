# nlp-service: chart ↔ 01prod/ai-lab drift & sync plan

Date: 2026-10-22
Scope: local chart `sources/nlp-service` (branch `main`, in sync with `eea/helm-charts`) vs. the
live Helm release in cluster **eea-01prod**, namespace **`ai-lab`** (note the hyphen — not `ailab`).

## 1. Release identification (live)

| Field | Value |
|---|---|
| Release | `nlp-service` |
| Namespace | `ai-lab` |
| Revision | 17 (status: deployed) |
| Last upgrade | 2025-08-29 16:37 UTC |
| Chart | `nlp-service-0.1.0` |
| App version | `v0.0.63` |

Other releases in the same namespace (context, not part of this chart):
`elastic` (elastic8-search-0.1.0, rev 7), `rsync` (rsync-1.4.0 for airflow-indexer, rev 5,
updated 2026-09-04), `airflow-indexer-es8` (failed).

### Verified: repo chart == deployed chart source

`helm template` of `sources/nlp-service` with the release's stored user values renders the
live rev-17 manifest **byte-for-byte** (verified 2026-10-22). There is no chart-source drift;
all drift is in (A) the release values and (B) manual post-upgrade edits.

## 2. Differences

### A. Release values (stored in the release) vs. chart `values.yaml` defaults

| Key | Chart default | Live (01prod/ai-lab) |
|---|---|---|
| `elastic.service.externalName` | `elastic.elastic-namespace.svc.cluster.local` | `es-master.ai-lab.svc.cluster.local` (svc `es-master` exists in `ai-lab`, ports 9200/9300) |
| `ingress.hosts[0].host` | `nlp-service.example.com` | `nlp-service.ai-lab-aws.eea.europa.eu` |
| `nlpSearchlib.resources.limits.nvidia.com/gpu` | `1` | `null` (GPU limit removed) |
| `persistence.keepVolumes` | `true` | `false` |
| `persistence.nlpServiceSrc.enabled` | `true` | `false` |
| `persistence.nlpcache.storageClass` | `nfs-rancher` | `local-path` |
| `persistence.nlplogs.storageClass` | `nfs-rancher` | `local-path` |
| `persistence.nlpServiceSrc.storageClass` | `nfs-rancher` | `local-path` (moot, disabled) |
| `global.tolerations.values[0..1]` | same | same (explicitly stored) |
| `ingress.hosts[0]` (extra map key) | — | junk value `{host: nlp-internal.ai-lab-aws.eea.europa.eu}` created by the Rancher UI question `ingress.hosts[0].host`; **ignored by the template** (template ranges over `.Values.ingress.hosts`) |
| `global.cattle.*` | — | injected automatically by Rancher, not relevant |

### B. Manual drift on live objects vs. the last applied manifest (rev 17)

All three NLP deployments carry `k8slens-edit-resource-version: v1` labels (nlp-searchlib,
tika; ingress too) → edited through the K8slens GUI after the last helm upgrade.

| Object | Live state (2026-10-22) | Chart/manifest expects |
|---|---|---|
| Deployment `nlp-service-tika` | image **`apache/tika:3.3.1.0-full`**; limits **4 CPU / 6Gi**, requests **2 CPU / 4Gi**; **nodeSelector and tolerations removed** | image `apache/tika:2.3.0-full`; limits 500m/1Gi, requests 250m/512Mi; `ReservedFor: AILab` + 2 tolerations |
| Deployment `nlp-service-nlp-searchlib` | **nodeSelector, tolerations, `runtimeClassName: nvidia` all removed**; image `eeacms/nlp-service:v0.0.63`, 22 env vars, resources (2000m/8Gi, no GPU), init container `cache-setup` — all unchanged | nodeSelector `ReservedFor: AILab`, 2 tolerations, `runtimeClassName: nvidia` |
| Deployment `nlp-service-rsync` | **nodeSelector and tolerations removed**; image `eeacms/rsync:latest` and resources unchanged | nodeSelector + tolerations present |
| Ingress `nlp-service-ingress` | host still `nlp-service.ai-lab-aws.eea.europa.eu`, but **backend re-pointed to `scrubber-app-service:80`** (chart: `nlp-service-nlp-searchlib:8000`) | backend `nlp-service-nlp-searchlib:8000` |
| PVC `nlp-service-nlpcache` (10Gi), `nlp-service-nlplogs` (5Gi) | **manually created 2025-12-30 on `nfs-rancher`**, no Helm labels/annotations, not release-managed; bound, in use by the deployments | chart requests same-named PVCs on `local-path` with `helm.sh/resource-policy: keep` (the `local-path` PVCs no longer exist) |

Why the scheduling edits: the pods currently run on plain CPU worker nodes
(`01prod-w08`, `01prod-w12`, `01prod-w19`) that carry **no** `ReservedFor: AILab` / `HasGPU`
labels and no GPU. With the chart defaults in place the pods would not schedule.

Pod ages confirm the edit window: tika pod 96d (~2026-07-18), nlp-searchlib pod 90d
(~2026-07-24), rsync pod 179d (~2026-05-26).

### C. Pre-existing chart-internal inconsistencies (independent of the cluster)

1. **Two questions files** coexist: `questions.yaml` and `questions.yml`. `questions.yaml`
   has stale defaults (node selector/toleration values pointing at a different lab
   environment, `local-path` storage class, `nlp_internal.ai-lab-aws.eea.europa.eu`
   host with an underscore typo); `questions.yml`
   matches `values.yaml` better. Only one is effective for Rancher — the two must be merged.
2. `questions.yaml` defines `namespace.create` / `namespace.name`, but the chart has **no
   `namespace` values section and no Namespace template**.
3. `questions.yaml` exposes `tika.enabled` / `rsync.enabled`, but the tika/rsync templates
   are **not conditional** on them.
4. `questions.yaml` models tolerations as a single key/value/effect, while the chart uses a
   `global.tolerations.values` list of two entries.
5. `questions.yml` `ingress.hosts[0].host` default is `nlp-service.example.com` (placeholder),
   `questions.yaml` default is the underscored internal host — neither matches production.

## 3. Timeline (evidence-based)

| Date | Event |
|---|---|
| 2025-08-24 | Chart added to repo; first deploy to `ai-lab` (ingress creationTimestamp 2025-08-24T13:04:58Z) |
| 2025-08-29 | Final chart commit (service-name rename, GPU limit as int); release rev 17 at 16:37 UTC with the values in §2-A |
| 2025-12-30 | NLP PVCs recreated manually on `nfs-rancher` (creationTimestamp 2025-12-30T13:07:58Z) |
| ~2026-01-14 | Chart re-packaged (`docs/index.yaml` digest) — source unchanged |
| ~2026-07-18 / 2026-07-24 | Manual K8slens edits (tika image/resources; nlp-searchlib + tika + rsync scheduling stripped; ingress backend re-point) |
| 2026-09-04 | Unrelated: `rsync` chart (bitnami, for airflow-indexer) upgraded in `ai-lab` |
| 2026-10-22 | Drift documented; Step 0 decisions resolved; Step 1 chart changes landed (sources only, not repackaged) |

## 4. Sync plan (chart ← 01prod/ai-lab)

Goal: a `helm upgrade` with the new chart reproduces the live state (no pod churn, no PVC
churn) and the chart defaults stop fighting production.

### Step 0 — Decisions (resolved 2026-10-22, by owner)

- **D1 — Ingress backend: KEEP `scrubber-app-service:80`.** The scrubber app is required
  on this ingress. Implemented as an `ingress.backend` override in the chart;
  `values.01prod.yaml` sets `service: scrubber-app-service`, `port: 80`.
- **D2 — Scheduling/GPU: opt-in, off by default.** `global.nodeSelector.enabled` and
  `global.tolerations.enabled` now default to `false`; `nvidia.com/gpu` limit and
  `runtimeClassName: nvidia` are gated behind `nlpSearchlib.gpu.enabled` (default `false`).
  AILab/GPU clusters re-enable via values.
- **D3 — Tika: ACCEPT live state as the new chart default.** `apache/tika:3.3.1.0-full`,
  limits 4 CPU/6Gi, requests 2 CPU/4Gi.
- **D4 — Storage: KEEP the existing PVCs. Policy: volumes are ALWAYS kept.**
  `nlp-service-nlpcache` (10Gi) and `nlp-service-nlplogs` (5Gi) on `nfs-rancher` stay in
  place; the chart requests the same name/size/class so the upgrade is a no-op on them
  (Helm adopts them, adds the `resource-policy: keep` annotation). `keepVolumes: true`
  is the chart default again, plus per-PVC `retain: true` (double protection on uninstall).
- **D6 — `nlpServiceSrc` (decided 2026-10-22, follow-up to the review of Step 1).**
  Chart default is `enabled: true` (original design: shared `/app` source volume).
  **01prod has run with it disabled since the very first deploy (2025-08-29)**: the app
  code comes from the `eeacms/nlp-service:v0.0.63` image, the live pod has no `/app`
  mount and no `nlp-service-nlp-service-src` PVC exists. Flipping it on in 01prod is
  NOT a values-only change: it creates a new 1Gi PVC, adds a volume/mount to
  nlp-searchlib **and** rsync (both pods restart), and an empty mount would hide the
  image's `/app` and break the app. Therefore:
  - the 01prod sync keeps `nlpServiceSrc.enabled: false` in `values.01prod.yaml`
    (spec-identical upgrade, zero downtime);
  - enabling it later is a planned operation: (1) provision the PVC, (2) copy the app's
    `/app` from the running container into the PVC (one-off helper pod or rsync via the
    `nlp-service-rsync` container), (3) flip the flag in a maintenance window.
- **D7 — S3 cache bootstrap (startup script) — ported (2026-10-22).** The
  "startup script that pulls the object from AWS S3" is the `cache-setup` init container
  (downloads `cache/cache_backup.tar.gz` from the `temp-cache-x231v-1` S3 bucket into the
  `nlpcache` volume at pod start). It already existed in the chart (added 2025-08-29) and
  is byte-identical to the running 01prod spec; it was **not** lost in the sync. It is now
  properly parameterised under `nlpSearchlib.cacheSetup` (`enabled`, `image`, `url`,
  `skipIfPresent`, `installDeps`) so the S3 object location can be changed via values
  instead of template edits. **Defaults reproduce the production script byte-for-byte**
  (verified by render), so the 01prod upgrade stays restart-free. Hardening flags
  (`skipIfPresent: true` → idempotent/faster restarts; `installDeps: false` → drop the
  unneeded `apk add`, alpine busybox ships wget/tar) are opt-in and must be applied as a
  planned change (pod restart).
- **D8 — Cache relocation to CMShare + image-baked cache (decided 2026-10-22).**
  The model-cache archive moves **off the temporary S3 bucket** (`temp-cache-x231v-1`)
  to **CMShare** (the in-cluster NextCloud service, chart `sources/cm-share`). The owner
  uploads the archive there; the resulting direct URL goes into
  `nlpSearchlib.cacheSetup.url` (values-only change, no template edit).
  The stated rationale for the target design: the runtime pull is fragile (network at
  pod start, temp bucket, `apk add` dependency) and the image's **outdated
  transformers/torch stack does not handle a missing/inconsistent cache gracefully at
  runtime** → the cache must be **pulled once and baked into the image**.

  **Cache modes are now first-class in the chart** (`nlpSearchlib.cacheSetup.mode`):

  | | download (current 01prod) | **seed (target — keeps the current PVC)** | no-PVC variant |
  |---|---|---|---|
  | `persistence.nlpcache.enabled` | `true` | **`true` — current PVC stays the live cache** | `false` |
  | `nlpSearchlib.cacheSetup.mode` / `enabled` | `download` / `true` (URL → CMShare after relocation) | `seed` / `true` | `—` / `false` |
  | what the init container does | downloads + extracts the archive | copies the image's baked cache (`/opt/nlp-cache-seed`) into the volume **once, only when empty**; init image = the nlp-service image; **no network at pod start** | none |
  | source of truth | cache archive (S3 → CMShare) | **PVC** (live, persistent, updatable without re-pushing the image); image seed = fallback for new/empty volumes | image |
  | pod start | slow, network-dependent | instant (seed skipped when populated), offline-safe | instant |
  | 01prod PVC `nlp-service-nlpcache` | in use | **stays in use** | orphaned (not chosen) |

  "Same policy" requirement: the PVC content and the image seed must follow the same
  cache policy (same model set — `deepset/roberta-base-squad2`, `nlp_250`, …). The seed
  image is built from the same archive generation; when the archive content changes,
  rebuild the seed image. The PVC wins at runtime (mount), so it can also be updated
  out-of-band via the rsync container.

  **Image build (eea/nlp-service repo — separate work item, local clone is stale).**
  The cache is baked at **`/opt/nlp-cache-seed`** (NOT `/root/.cache` — the PVC mount
  would hide it). Recommended: dedicated cache base image so the multi-GB layer is not
  re-pushed on every app change:
  ```dockerfile
  # eeacms/nlp-service-cache:<tag> — rebuilt only when the archive changes
  FROM alpine:3.18
  ARG CACHE_URL   # CMShare direct link to the cache backup tarball
  RUN apk add --no-cache wget tar \
   && wget -O /tmp/cache_backup.tar.gz "$CACHE_URL" \
   && mkdir -p /opt/nlp-cache-seed \
   && tar -xzf /tmp/cache_backup.tar.gz -C /opt/nlp-cache-seed --strip-components=1 \
   && rm /tmp/cache_backup.tar.gz
  ```
  ```dockerfile
  # eeacms/nlp-service:v0.0.64 — app image
  FROM eeacms/nlp-service-cache:<tag>
  # ...existing app build...
  ```
  Which branch the `v0.0.63` image was built from needs confirming (`refactor-v0.0.64`
  looks like the next-version branch); do not commit against the stale local clone.

  **01prod migration (planned change, maintenance window — one pod restart):**
  1. Upload the cache archive to CMShare; verify the direct URL downloads intact.
  2. Build + push the cache base image and `eeacms/nlp-service:v0.0.64` (or
     `v0.0.63-cache`) from it.
  3. Smoke-test the new image standalone: `/opt/nlp-cache-seed` populated, services
     answer **with the network cut** (proves no runtime fetch needed).
  4. `helm upgrade` with `values.01prod.yaml` plus:
     `nlpSearchlib.image.tag: v0.0.64`, `nlpSearchlib.cacheSetup.mode: seed`
     (PVC stays mounted; the seeded init container is a no-op on the already-populated
     volume; startup = model load only, no multi-GB download).
  5. Verify: pods Running, API responsive, init container log says
     "Cache volume already populated, skipping seed".
  6. Rollback path: revert to `image.tag: v0.0.63` + `cacheSetup.mode: download`
     (with the CMShare URL) — the PVC still exists and is populated.
- **D5 — Internal host: ADD `nlp-internal.ai-lab-aws.eea.europa.eu`** as a proper second
  entry in `ingress.hosts` (chart default and `values.01prod.yaml`).
 - **D9 — Scrubber app becomes release-owned (decided 2026-10-23).** The scrubber
   (ConfigMap `scrubber-app-source`, Deployment `scrubber-app`, ClusterIP
   `scrubber-app-service`, and the two LoadBalancer services `scrubber`
   → 10.50.7.46 and `elastic-lb` → 10.50.7.58, both 9200→9292) was created manually in
   01prod with no Helm ownership. It moves **into the nlp-service release**
   (`scrubber.enabled`, app source shipped in `files/scrubber/`). **LB IP constraint:**
   the public endpoint IPs must stay in place. Prevention layers, in order:
   (1) the rendered LB services are spec-identical to live, so a normal upgrade
   doesn't touch them; (2) the LB services carry `helm.sh/resource-policy: keep`
   (per-entry `keep`, default `true`), so a `helm uninstall`/reinstall can never
   delete and reallocate them; (3) `loadBalancerIP` is pinned to the IP MetalLB
   currently holds, so even a manual delete/recreate gets the same IP back —
   with the residual caveat that the pin only works while the IP is still in the
   MetalLB pool (pool governance + monitoring below); (4) the two LB services are
   redundant (two IPs, same backend). **Helm 4 caveat:** an `helm upgrade` will
   NOT import an existing object that lacks Helm ownership metadata (verified on
   01dev: "cannot be imported … missing key app.kubernetes.io/managed-by"), so the
   cutover has a one-time pre-step that stamps the ownership labels/annotations onto
   the five live scrubber objects first (see Step 2).

### Step 1 — Chart changes (DONE 2026-10-22 — sources only, NOT repackaged)

> Repackaging (`update_docs.sh` → `docs/index.yaml` + tgz) is a **separate step that
> requires explicit consent** and has not been run.

1. `values.yaml` — all §2-A defaults aligned with production:
   - `elastic.service.externalName` → `es-master.ai-lab.svc.cluster.local`
   - `ingress.hosts` → `nlp-service.ai-lab-aws...` + `nlp-internal.ai-lab-aws...`
   - new `ingress.backend: {service: "", port: 0}` override hook (empty/0 = old behaviour)
   - `nlpSearchlib.gpu.enabled: false`; `nvidia.com/gpu` removed from default limits
   - `global.nodeSelector.enabled` / `global.tolerations.enabled` → `false`
   - `tika.image.tag` → `3.3.1.0-full`; `tika.resources` → limits 4/6Gi, requests 2/4Gi
   - `persistence.keepVolumes` stays `true` (policy: always keep volumes);
     `nlpServiceSrc.enabled` stays `true` as chart default — but `values.01prod.yaml`
     pins it to `false` to match the 01prod runtime (see D6)
2. `templates/nlp-searchlib-deployment.yaml` — explicit resources block with GPU limit
   gated on `nlpSearchlib.gpu.enabled`; `runtimeClassName: nvidia` gated the same way.
3. `templates/ingress.yaml` — backend service/port honour `ingress.backend` override
   (defaults keep `<fullname>-nlp-searchlib:<service.port>`).
3b. `templates/nlp-searchlib-deployment.yaml` — S3 `cache-setup` init container
    parameterised via `nlpSearchlib.cacheSetup.*` (D7); default render byte-identical
    to the running 01prod script.
4. `questions.yaml` — merged the duplicate `questions.yaml`/`questions.yml` into one
   correct file (stale env-specific/`local-path`/underscore-host defaults gone, dead
   `namespace.*`/`tika.enabled`/`rsync.enabled` questions removed, new
   `nlpSearchlib.gpu.enabled`, second ingress host, backend override questions).
   `questions.yml` deleted.
5. `values.01prod.yaml` — new, self-documenting 01prod override file
   (elastic externalName, both ingress hosts, scrubber backend, scheduling off, nfs-rancher).
6. **Scrubber app moved into the release (D9, 2026-10-23):**
   - `files/scrubber/{Gemfile,config.ru,scrub_keys.json,scrubber_app.rb}` — the exact
     app source from the live 01prod ConfigMap (17 KB Ruby proxy).
   - `templates/scrubber.yaml` — ConfigMap `scrubber-app-source` (data via `.Files.Get`),
     Deployment `scrubber-app` (spec-identical to live: ruby:3.2-alpine, puma :9292,
     /health probes, 500m/512Mi 100m/128Mi, `app: scrubber-app` selector), ClusterIP
     `scrubber-app-service` (80→9292), plus a `scrubber.loadBalancers` list (each:
     name/port/targetPort/`loadBalancerIP`).
   - `values.yaml` — `scrubber.enabled: false` default (opt-in), `scrubber.*` block.
   - `values.01prod.yaml` — `scrubber.enabled: true` with the two live LB services and
     their IPs **pinned** (`scrubber` → 10.50.7.46, `elastic-lb` → 10.50.7.58) so the
     public endpoints keep their IP even if a service is deleted and recreated.

Verified by render (2026-10-22/23):
- `helm lint` — 0 failures.
- defaults: backend `nlp-service-nlp-searchlib:8000`, no nodeSelector/tolerations/runtimeClass.
- `values.01prod.yaml`: backend `scrubber-app-service:80` on both hosts, tika 3.3.1.0-full
  4/6Gi, PVCs nfs-rancher, no scheduling constraints.
- `--set nlpSearchlib.gpu.enabled=true --set global.nodeSelector.enabled=true --set global.tolerations.enabled=true`:
  GPU limit, `runtimeClassName: nvidia`, nodeSelector + both tolerations all render.
- `values.01prod.yaml` render re-checked after D6/D7: spec-identical to live
  (only a YAML whitespace normalisation on `command:`), S3 init script byte-for-byte.

Expected one-time diff on `helm upgrade` with `values.01prod.yaml`: ingress gains the
`nlp-internal` host rule; PVCs get Helm ownership + `resource-policy: keep` annotation
(spec untouched); deployments render spec-identical to live → **no pod churn**;
scrubber ConfigMap/Deployment/Services are adopted (spec-identical → the scrubber pod
does NOT roll); the two LB services gain `loadBalancerIP` set to the IP MetalLB already
allocated to them (idempotent — the IP must be verified unchanged afterwards) plus the
`helm.sh/resource-policy: keep` annotation (metadata only).

### Step 1 — Chart changes (`sources/nlp-service`)

1. `values.yaml`:
   - `elastic.service.externalName: es-master.ai-lab.svc.cluster.local`
   - `ingress.hosts[0].host: nlp-service.ai-lab-aws.eea.europa.eu` (+ second host per D5)
   - remove `nvidia.com/gpu` from `nlpSearchlib.resources.limits`; add
     `nlpSearchlib.gpu.enabled: false` and only render
     `limits.nvidia.com/gpu: 1` + `runtimeClassName: nvidia` when enabled (edit
     `templates/nlp-searchlib-deployment.yaml`)
   - `global.nodeSelector.enabled: false`, `global.tolerations.enabled: false` (keep the
     `AILab`/`HasGPU` values so GPU clusters can re-enable with one flag)
   - `tika.image.tag: 3.3.1.0-full`
   - `tika.resources`: limits `4`/`6Gi`, requests `2`/`4Gi`
   - `persistence.nlpServiceSrc.enabled: false`
   - `persistence.keepVolumes: false` (keep per-PVC `retain: true` so the data PVCs survive
     uninstall)
   - `ingress.backend: {service: nlp-searchlib, port: 8000}` (new, overridable per D1)
2. `templates/ingress.yaml`: use the new `ingress.backend` (default = current behaviour).
3. Questions files: **merge into a single `questions.yaml`** (drop `questions.yml`), fixing:
   storage class defaults (`nfs-rancher`), ingress host, remove/replace the
   `namespace.*` questions (or implement a Namespace template), remove the dead
   `tika.enabled`/`rsync.enabled` questions (or add the template gates), fix the GPU
   question to the new `nlpSearchlib.gpu.enabled`, update tika tag/resources.
4. Add `sources/nlp-service/values.01prod.yaml` capturing the 01prod overrides
   (externalName, ingress host/backend per D1, storage class, scheduling flags) so the
   production deploy is reproducible from the repo.
5. Release: follow repo convention — keep chart version `0.1.0`, bump `appVersion` only if
   the image changes, run `./update_docs.sh nlp-service` to refresh `docs/index.yaml` +
   `docs/nlp-service-0.1.0.tgz` (new digest makes the upgrade detectable).

### Step 2 — One-time cluster sync (zero downtime)

Design goal: **no pod restart, no data risk**. With the Step 1 chart +
`values.01prod.yaml`, the rendered deployments are spec-identical to the live ones, so
the upgrade touches nothing running:
- Deployments (nlp-searchlib, tika, rsync): spec-identical → no rollout, no restart.
- PVCs: adopted, annotation only (keep flag) → data untouched.
- Ingress: adds the `nlp-internal` host rule (additive; nginx ingress controller
  reloads in place).
The only way this upgrade could cause downtime is if someone re-enables
`nlpServiceSrc` in the values (pod restarts, see D6) — that is deliberately a separate
planned operation. Still, do it during a quiet window and keep the pre-flight backups.

Pre-flight (all read-only):
```bash
KUBE=~/.kube/eea-01prod.yaml
helm --kubeconfig $KUBE get values nlp-service -n ai-lab > backup-values-$(date +%F).yaml
kubectl --kubeconfig $KUBE get deployments,svc,ingress,pvc -n ai-lab \
  -l app.kubernetes.io/instance=nlp-service -o yaml > backup-live-$(date +%F).yaml
kubectl --kubeconfig $KUBE get pvc nlp-service-nlpcache nlp-service-nlplogs -n ai-lab -o yaml  # confirm PV uids
kubectl --kubeconfig $KUBE get svc scrubber elastic-lb -n ai-lab \
  -o jsonpath='{range .items[*]}{.metadata.name} {.status.loadBalancer.ingress[0].ip}{"\n"}{end}'  # record LB IPs
```

One-time scrubber ownership pre-step (required by Helm 4 — see D9): the five live
scrubber objects have no Helm ownership metadata, and Helm 4 refuses to import such
objects during `helm upgrade`. Stamp the ownership keys first (metadata only — no spec
change, no pod action; idempotent):
```bash
KUBE=~/.kube/eea-01prod.yaml
for k in cm/scrubber-app-source deploy/scrubber-app svc/scrubber-app-service svc/scrubber svc/elastic-lb; do
  kubectl --kubeconfig $KUBE label $k -n ai-lab \
    app.kubernetes.io/managed-by=Helm app.kubernetes.io/instance=nlp-service --overwrite
  kubectl --kubeconfig $KUBE annotate $k -n ai-lab \
    meta.helm.sh/release-name=nlp-service meta.helm.sh/release-namespace=ai-lab --overwrite
done
```

Server-side dry-run (RUN 2026-10-23 — PASSED, with the packaged chart +
`values.01prod.yaml`, after the pre-step): `Dry run complete`, no import errors, no
SSA conflicts, release history untouched (still rev 17 deployed), live objects
untouched afterwards (ingress still 1 host, LB IPs still 10.50.7.46/10.50.7.58).
Re-verified from the devbox 2026-11-03 (restored `values.01prod.yaml`, sources
chart, same values file): PASSED again, history still rev 17, live untouched —
the rev-18 cutover is reproducible from this worktree.
Diff of the rendered manifest against the live baseline (backups in
`/tmp/opencode/nlp-sync/backup-01prod-2026-10-23-1309/`) — the complete list of
changes the real upgrade will make:

| object | change | effect |
|---|---|---|
| Ingress `nlp-service-ingress` | + `nlp-internal` host → `scrubber-app-service:80` | in-place nginx reload, no downtime |
| PVC `nlp-service-nlpcache` / `nlp-service-nlplogs` | Helm labels + `resource-policy: keep` only (spec identical; live-only `volumeMode`/`volumeName` kept by merge) | stay Bound to the same PVs (`pvc-3d9238b1…`, `pvc-169cd69b…`) |
| ConfigMap `scrubber-app-source` | Helm labels only (data byte-identical to live) | no action |
| Deployment `scrubber-app` | Helm labels only (pod template identical) | **scrubber pod does NOT roll** |
| Service `scrubber-app-service` | Helm labels only | no action |
| Service `scrubber` / `elastic-lb` | Helm labels + `keep` annotation + `loadBalancerIP` pinned to the IP MetalLB already holds | idempotent for MetalLB — EXTERNAL-IP stays 10.50.7.46 / 10.50.7.58 |
| Deployments `nlp-service-nlp-searchlib` / `-rsync` / `-tika` | none (rendered pod templates identical to live; `cpu: 2` vs `2000m` is the same quantity) | **zero pod churn** |

No objects created or deleted. Churn baseline (pod UIDs) captured in the same
backup dir for the post-upgrade comparison.

Upgrade (explicit values, **not** `--reuse-values`, so the stale overrides in the stored
values — `storageClass: local-path`, GPU `null`, junk `hosts[0]` key — get cleaned up):
```bash
helm --kubeconfig $KUBE upgrade nlp-service <chart> -n ai-lab -f values.01prod.yaml
```

Why this is safe (verified):
- **PVCs**: new chart requests `nlp-service-nlpcache`/`nlp-service-nlplogs` with size and
  storage class identical to the live (manual) PVCs → 3-way merge is a no-op; Helm will
  adopt them (adds release ownership). The old `local-path` request would have failed
  (immutable `storageClassName`) — hence Step 1 must land first.
- **Deployments**: rendered spec will equal the live spec (image, env, resources, no
  scheduling constraints) → no pod restart, except possibly tika if D3 values differ from
  live (they won't).
- **Ingress**: only changes if D1 says "revert" (then expect a brief re-routing) or if the
  new backend override is used (no change).

Post-upgrade verification:
```bash
helm --kubeconfig $KUBE get manifest nlp-service -n ai-lab | diff - <(kubectl --kubeconfig $KUBE get deployments,svc,ingress,pvc -n ai-lab -l app.kubernetes.io/instance=nlp-service -o yaml | kubectl apply --dry-run=client -f - 2>/dev/null)  # or eyeball
kubectl --kubeconfig $KUBE get pods -n ai-lab -l app.kubernetes.io/instance=nlp-service -w
kubectl --kubeconfig $KUBE get pvc -n ai-lab | grep nlp-service   # still Bound, same PVs
kubectl --kubeconfig $KUBE get ingress nlp-service-ingress -n ai-lab -o jsonpath='{.spec.rules[0].http.paths[0].backend}'
# LB IPs MUST be unchanged (D9) — compare with the pre-flight record:
kubectl --kubeconfig $KUBE get svc scrubber elastic-lb -n ai-lab -o wide
# functional: curl the service port (port-forward 8000 for nlp, 9998 for tika),
# and the scrubber health endpoint (port 9292 /health -> {"status":"healthy",...})
```

Rollback: `helm --kubeconfig $KUBE rollback nlp-service -n ai-lab` (rev 17 is retained;
manual live objects are untouched by the upgrade, so rollback is low-risk).

#### 01dev/ailab upgrade rehearsal (RUN 2026-10-22 — PASSED)

The full 01prod `ai-lab` state was recreated in 01dev namespace `ailab` and the
upgrade (old chart → Step-1 chart + `values-01dev-ailab.yaml`) was executed for real:

Recreation (what was deployed in `ailab` before the upgrade):
- `nlp-service` release from the **original** deployed chart
  (`docs/nlp-service-0.1.0.tgz`, rev 1) with values mirroring the 01prod live end-state:
  no scheduling fields, no GPU, tika `3.3.1.0-full` 4/6Gi 2/4Gi, ingress backend
  `scrubber-app-service:80`, image v0.0.63, PVCs `nfs-client` 10Gi/5Gi.
  Two 01prod manual drifts are baked into a scratch copy of the old chart instead of
  being applied post-install (equivalent end-state): `runtimeClassName: nvidia` removed,
  ingress backend `scrubber-app-service:80`.
- `scrubber-app` deployment + `scrubber-app-service` + `scrubber-app-source` ConfigMap
  (byte-identical to 01prod, fetched live).
- `elastic` release (elastic8-search, 1 data + 1 master, `nfs-client`) so the
  `elastic` ExternalName service resolves and the app can create its indices.

Result of `helm upgrade` (verified by pod/PVC UIDs before vs. after):

| object | result |
|---|---|
| PVC `nlp-service-nlpcache` / `nlp-service-nlplogs` | **same UID, still Bound — preserved** |
| deployment `tika` (pod) | **no churn** (same pod UID; spec identical) |
| deployment `rsync` (pod) | **no churn** (same pod UID) |
| `scrubber-app`, elastic release | untouched (not part of the release) |
| ingress `nlp-service-ingress` | gained `nlp-internal.ai-lab-aws.eea.europa.eu` host rule, backend unchanged (`scrubber-app-service:80`) |
| deployment `nlp-searchlib` (pod) | rolled — **dev-only reasons** (see deviations below); new pod 1/1 Running, 0 restarts, `/api/sys/initialized` → `true` |

Post-upgrade functional state: ES cluster serving (app-created indices
`data_searchui`/`data_searchui-feedback` present), nlp app up and talking to ES,
scrubber `/health` → `{"status":"healthy","proxy":"active"}`, tika 9998 up.

Deviations from 01prod in the rehearsal (all documented, none affect the 01prod plan):
- Storage class `nfs-client` (01dev's only SC) instead of `nfs-rancher`; PVCs are
  Helm-managed here, unmanaged in 01prod (the unmanaged-adoption edge is covered by the
  green 01prod server-side dry-run).
- `nlp-searchlib` rolled in 01dev because (a) the dev replica hardened the cache-setup
  init (resumable wget, see findings) and (b) the replica's stored values used `cpu: 2`
  vs the chart's `2000m` (equal quantities; in 01prod the stored value and the render
  are both `2000m` → 3-way merge keeps the live value → no churn there).

Findings worth carrying into the 01prod runbook:
1. **cache-setup init has no download timeout/retry.** On 01dev the S3 egress
   (`temp-cache-x231v-1.s3.eu-west-1.amazonaws.com`) stalled at ~250–300 MB and the
   plain `wget` hung indefinitely (4 separate stalls). A resumable variant
   (`wget -c --timeout=30 --tries=3` in a retry loop with `tar -tzf` integrity check
   before extracting) completed reliably. 01prod's egress path is stable, but if a
   01prod pod ever stays in `Init:0/1` for more than ~10 min, deleting the pod is the
   remedy. Candidate chart follow-up: make the download flags configurable under
   `nlpSearchlib.cacheSetup`.
2. **Init failure is graceful but a failed extract corrupts the PVC cache.** The init
   script has no `set -e`: a failed wget/tar still exits 0, so the app starts on the
   cache already on the PVC. But `tar` on a truncated archive overwrites exactly one
   cache file (the entry at the EOF offset) with partial data — here it truncated the
   DPR model weights and the app crash-looped until a full clean re-extract. Avoid
   repeatedly force-failing the init on a live PVC; if it happens, re-run the full
   download + extract to repair.
3. **Node-specific kernel hardening:** 01dev-w18 denies the executable stack that
   `libtorch_cpu.so` requires (`cannot enable executable stack ... Permission denied`)
   → torch import fails → crash-loop. A rescheduled pod on another node ran fine.
   If a 01prod node were to get such hardening, pods would need to be rescheduled.
4. **Pre-existing app bug (same in 01prod):** `GET /api/sys/version` returns 500
   (`PackageNotFoundError: NLPService`); unrelated to the chart/upgrade.

#### 01dev/ailab uninstall/reinstall test (RUN 2026-10-23 — PASSED)

Additional validation on the same 01dev replica: full `helm uninstall nlp-service`
followed by a fresh `helm install` (new chart + `values-01dev-ailab.yaml`):

- Both PVCs carried `helm.sh/resource-policy: keep` (from `keepVolumes: true`), so the
  uninstall **kept them** — Helm reported "These resources were kept due to the
  resource policy: nlp-service-nlpcache, nlp-service-nlplogs". All other release
  objects (deployments, services, ingress) were deleted; the `elastic` release and
  `scrubber-app` (not release-owned) were untouched.
- The fresh `helm install` **adopted the pre-existing, release-unowned PVCs** without
  any "already exists" error; release labels came back on them. Same PVC UIDs
  throughout (`ec1df5c8…` / `6c882271…`).
- Cache data survived the round trip byte-for-byte: 127 files / 2,476,142,396 bytes
  before == after, and the DPR model weights file md5
  (`adbff12137b054ae1a7a9077f6dcc3ba`) was identical.
- App came back 1/1 Running, 0 restarts, `/api/sys/initialized` → `true`; ingress
  recreated with both host rules.

Implication for 01prod: even in a worst-case full uninstall/reinstall, the
"keep volumes" policy protects the data. (The 01prod live PVCs are unmanaged and
unannotated, so an uninstall would leave them alone as well — they are not owned by
the release.)

#### 01dev/ailab scrubber adoption test (RUN 2026-10-23 — PASSED)

Validated the D9 scrubber-into-release change on the same 01dev replica:
- Chart now ships the scrubber ConfigMap/Deployment/Services (app source in
  `files/scrubber/`, rendered spec byte-matches the live 01dev objects, which are
  themselves byte-mirrors of 01prod).
- First `helm upgrade` **failed exactly as predicted for 01prod**: Helm 4 refused to
  import the unowned ConfigMap ("invalid ownership metadata; missing key
  app.kubernetes.io/managed-by"). No spec of any scrubber object changed.
- After stamping the five ownership keys (labels + `meta.helm.sh/*` annotations) on
  the live objects, the upgrade **adopted all three with zero churn** — the scrubber
  pod kept its UID (no roll, `/health` stayed `{"status":"healthy","proxy":"active"}`)
  and the ConfigMap data was verified byte-identical pre/post.
- 01dev has no LB provisioner (no MetalLB), so `scrubber.loadBalancers` stays `[]`
  there; the pinned-LB render was verified for 01prod: both services render with
  `loadBalancerIP` 10.50.7.46 / 10.50.7.58, port 9200 → targetPort 9292.

### Step 3 — Hygiene (prevent re-drift)

- No more K8slens/kubectl edits on release objects; change via `helm upgrade -f`.
- Any emergency manual edit must be followed by a `helm get values` + patch of the repo
  chart (this doc is the format to follow).
- Record rev 18 details back in this file when the sync runs.
- **Protect the pinned LB IPs (D9).** The chart-side guards (spec-identical render +
  `resource-policy: keep` + `loadBalancerIP` pin) cover upgrade/uninstall/reinstall.
  The residual risk is the IP leaving the MetalLB pool or the service being deleted
  out-of-band. Mitigations to put in place:
  1. **Alert on a missing LB IP** — the failure mode is a LoadBalancer service with no
     `EXTERNAL-IP` (stuck Pending). Alert on `kube_service_status_loadbalancer_ingress
     == 0` (kube-state-metrics) for the two services, and/or on MetalLB's
     `metal_lb_available_addresses` dropping to 0 for `01prod-pool` (pool exhaustion).
     This is the only layer that catches a pool change or a manual `kubectl delete svc`.
  2. **Treat the pool CIDR as owned state** — document that `10.50.7.46` and
     `10.50.7.58` are reserved for `ai-lab:scrubber` / `ai-lab:elastic-lb`; any change
     to the MetalLB `01prod-pool` range (cluster-level, RKE2 metallb config) must first
     check these two services. The pin is only as good as the pool still containing it.
  3. **Don't `kubectl delete` the LB services by hand** — if decommissioning is ever
     wanted, remove them from `scrubber.loadBalancers` and let Helm own the deletion
     (after clearing the keep policy), so the IP release is deliberate and audited.

## 5. Raw evidence

Captured 2026-10-22 into `/tmp/opencode/nlp-sync/`:
`live-values.yaml` (release user values), `live-manifest.yaml` (rev 17),
`live-deployments.yaml`, `live-pvcs.yaml`, `live-ingress.yaml`, `live-history.txt`,
`repro-values.yaml` + `rendered-manifest.yaml` (render proof, §1).

## 6. Follow-up: `airflow-indexer-es8` headless-chrome wedge (2026-11-03)

Same namespace, separate release (`airflow-indexer-es8`, rev 4 deployed / rev 5 failed
2026-07-15 on a webserver-service duplicate-port patch). The headless-chrome SSR
route (`POST /content`) wedges under accumulated Chrome state
(`ProtocolError: Target.createTarget`); as of 2026-11-03 the live pod had restarted
31 times since 2026-10-29. A deep liveness probe is impossible with image
`eeacms/headless-chrome-api:0.1.16` (verified: `GET /` is a shallow "ready to serve";
the real SSR route is POST and cannot be an httpGet probe). Fix is layered:

### Change set (in `sources/airflow-indexer-es8`, chart 0.1.1, NOT repackaged)

1. `templates/headless-chrome-api-deployment.yaml` — container `ports` (3000) +
   `readinessProbe`/`livenessProbe` on `httpGet / :3000`, gated on
   `headlessChromeApi.probes.enabled` (default `true`).
2. NEW `templates/headless-chrome-restart-cronjob.yaml` — ServiceAccount + Role
   (`pods get/list/delete` in the release namespace) + RoleBinding + CronJob
   (default schedule `30 4 * * *` UTC, `concurrencyPolicy: Forbid`, 2/2 history
   limits), gated on `headlessChromeApi.restart.enabled` (default `false`).
   The job runs `kubectl delete pod -l app.kubernetes.io/component=headless-chrome-api,app.kubernetes.io/instance=<release> --wait=false`
   so the pod is recreated *before* 23 days of accumulated Chrome state hard-fail it.
   Cost: ~30 s scrape interruption per run.
3. `values.yaml` — `headlessChromeApi.service.port` (3000), `headlessChromeApi.probes.*`
   (initialDelay/period/timeout/failureThreshold: readiness 10/10/5/3,
   liveness 60/30/10/3), `headlessChromeApi.restart.*` (schedule, image).
4. NEW `values.01prod.yaml` — reproduces the release's stored user values
   (`airflowInit.enabled: false`, `ide.service.port: 8080`,
   `ingress.hosts[0].host: airflow-indexer.ai-lab-aws.eea.europa.eu`,
   `logstash.env.LS_HEAP_SIZE: 3072m`; junk `hosts[0]` map key and Rancher-injected
   `global.cattle.*` dropped) and sets `headlessChromeApi.restart.enabled: true`.
5. `questions.yml` — added probe/restart questions to the "Headless Chrome API" group.

### CronJob image selection (verified 2026-11-03 on 01prod)

- `bitnami/kubectl:1.33` / `:1.31` — **not pullable** (Bitnami public images removed
  from docker.io, `not found`).
- `registry.k8s.io/kubectl:v1.33.3` — **not pullable** from 01prod.
- `alpine/k8s:1.33.3` — **pulls and runs** (one-shot pod in `ai-lab`; `kubectl
  version --client` → v1.33.3, matches cluster v1.33.10). Chosen.

### Verification (2026-11-03)

- `helm lint` — 0 failures.
- Manifest diff (stored rev-5 manifest vs. `helm template` with `values.01prod.yaml`):
  every existing release object is **byte-identical** except the headless-chrome
  Deployment (gains `ports` + probes); new objects are the 4 restart-k8s objects.
  All live manual drift (chrome memory 2Gi/1Gi, `restartedAt` annotations,
  ide `codercom/code-server:4.117.0` repoint, webserver svc port 8080, extra env
  vars) is preserved because the rendered manifest equals the stored one for those
  objects → the 3-way merge is a no-op on them. **No pod churn except the intended
  headless-chrome rolling restart; no PVC/service/ingress changes.**
- Server-side dry-run (`helm upgrade --dry-run=server -f values.01prod.yaml`) —
  PASSED: release history untouched (rev 5 still failed), no import/SSA conflicts,
  live objects untouched afterwards, pre-upgrade hook job did not fire
  (helm 3.19 skips hooks on `--dry-run=server`).
- Churn baseline (pod UIDs) captured 2026-11-03 in
  `/tmp/aies8/pod-uid-baseline-2026-11-03.json`.

### Remaining before the upgrade (needs sign-off)

1. Repackage the chart (`update_docs.sh airflow-indexer-es8`) + bump to 0.1.2 —
   explicit consent, same gate as the nlp-service repackaging.
 2. Run the real `helm upgrade airflow-indexer-es8 <chart> -n ai-lab -f values.01prod.yaml`
    (→ rev 6, clears the stale rev-5 `failed` state). Expect: the 4 new chrome
    objects created, headless-chrome pod rolls once (~30 s scrape pause), the ide
    pod rolls once (see §7), everything else untouched. The pre-upgrade
    `eea-crawler-config` hook WILL run for real (it re-fetches crawler config into
    the config PVC; the rev-5 upgrade ran it fine). **Prerequisite:** create the
    `airflow-indexer-es8-ide-password` Secret in `ai-lab` first (see §7) — the
    upgrade references it.
3. Verify: release `deployed`, probes present, CronJob fires on schedule (trigger
   once manually for proof: `kubectl -n ai-lab create job --from=cronjob/<name> x`),
   pod UIDs match the baseline for all non-chrome deployments.
4. Follow-ups (out of scope): upstream deep `/health` endpoint in
   `eeacms/headless-chrome-api` (makes the CronJob redundant); Graylog alert on
   `ProtocolError: Target.createTarget`; optional `replicaCount: 2` for zero
   scrape interruption during the daily restart.

## 7. Follow-up: `airflow-indexer-es8` ide (code-server) data permissions (2026-11-03)

### Findings (read-only inspection of 01prod)

- The ide pod runs `codercom/code-server:4.117.0` as **uid 1000 (`coder`)**
  (the image's own user; the `PUID`/`PGID`/`C9_*`/`HOMEDIR` envs in the live pod
  are all dead config — verified against `/proc/1/cmdline`: entrypoint is
  `dumb-init /usr/bin/code-server --bind-addr 0.0.0.0:8080 .` + the deployment
  args, and nothing in the image consumes those envs).
- The airflow worker/scheduler/webserver run as **root (uid 0)** and mount the
  **same RWX NFS PVC** `airflow-indexer-config-es8` (server 10.2.200.2,
  `nfs-rancher` per-PVC subdir) that the ide mounts at `/config` and
  `/workspace/config` (it holds the DAG git repo).
- **Ownership flip-flop (root cause of the permission problems):** any
  file/dir the airflow side creates lands `root:root` 644/755 (umask 022) →
  code-server (uid 1000) gets EACCES in the editor; conversely nothing breaks
  for airflow (root bypasses permissions). The current clean state
  (100% 1000:1000, 777 dirs, zero errors in the last 48 h) comes from a
  **one-off `chown -R 1000:1000` + manual `fsGroup: 0`/`supplementalGroups: [0]`
  on 2026-07-15** — not self-healing: the next ide pod loss starts without it,
  and `fsGroup` only chowns the volume root at mount time, never new files.
- **Plaintext IDE password** in `/workspace/config/.config/code-server/config.yaml`
  on the shared PVC (readable by the airflow root pods and any NFS client),
  while the IDE is externally exposed via the manual NodePort svc `temp`
  (30944 → ide, node 10.120.10.181, per the Rancher publicEndpoints annotation).
- Chart drift: `ide-deployment.yaml` in the chart still rendered the
  cloud9-era pod (3 envs, 2 mounts, no args, no fsGroup); the entire
  code-server setup (image, args, 4 mounts, fsGroup, `restartedAt`
  2026-07-24) was applied manually. Any future upgrade touching the ide
  deployment risked reverting it to cloud9.

### Change set (in `sources/airflow-indexer-es8`, staged, NOT repackaged)

- `templates/ide-deployment.yaml` rewritten to the live code-server spec:
  image `codercom/code-server:4.117.0` (now a values default), the live args
  (`--user-data-dir /workspace/data --extensions-dir /workspace/extensions
  --config /workspace/config/.config/code-server/config.yaml --bind-addr
  0.0.0.0:8080`), mounts `/config` + `/workspace` + nested `/workspace/config`
  (config PVC double-mounted, as live), pod `securityContext`
  `fsGroup: 0`/`supplementalGroups: [0]` (as live). Dropped: dead envs, and
  the pointless `/app` mount (workspace PVC shadowing the image dir; image
  verified to not need it — the live pod runs fine with `/app` masked).
- **Self-healing ownership:** new root `initContainer`
  (`busybox:latest`, repo convention) runs
  `chown -R 1000:1000 /config /workspace` on every ide pod start, so
  root-owned files from the airflow side are reclaimed automatically. Airflow
  is unaffected (root bypasses permissions).
- **Password via Secret:** optional `ide.passwordSecretName` (values, default
  ""); when set, a `PASSWORD` env from that Secret (key `password`) overrides
  the config-file password. `values.01prod.yaml` sets
  `airflow-indexer-es8-ide-password`. `questions.yml` gains the matching
  question + updated image defaults.
- The Secret itself is **not in the repo** (no secrets in git). Draft manifest:
  `/tmp/aies8/ide-password-secret.yaml` (local only), password rotated —
  recorded for the owner out-of-band.

### Verification (2026-11-03)

- `helm lint` clean; render 01prod = 26 objects, identical count before/after
  the ide change (the init container is not a new object).
- Rendered ide vs live ide: image/args/volumes/fsGroup/resources/ports
  byte-same; deltas are exactly {+initContainer, env 9→2
  (TZ, PASSWORD), -`/app` mount} — a single expected ide pod rollout.
- Server-side dry-run `--dry-run=server` PASSED (exit 0, history still rev 4
  deployed / rev 5 failed, live ide deployment unchanged, pod
  `...-ide-65f4f9b944-gq8q2` still up from 2026-10-27, 0 restarts).

### Remaining (needs sign-off, rides the rev-6 upgrade)

1. **Before** the upgrade: create the Secret
   (`kubectl apply -f /tmp/aies8/ide-password-secret.yaml`), else the rolled ide
   pod fails with a missing secretRef.
2. Upgrade (see §6 list, item 2) — the ide pod rolls once: init chown runs,
   code-server comes back with the Secret-backed password. **Login to the IDE
   with the new password after the roll** (the old one stops working).
3. Hygiene (consented step, via `kubectl exec`): delete the `password:` line
   from `/workspace/config/.config/code-server/config.yaml` so no plaintext
   credential remains on the PVC.
4. Optional follow-up: remove the manual NodePort svc `temp` + the Rancher
   publicEndpoints annotation if the external IDE access is no longer needed;
   long-term uid alignment of the airflow pods (`AIRFLOW_UID/GID=1000`) would
   make the init chown redundant but is a bigger change (whole airflow stack
   rolls) — parked.

## 8. Follow-up: security hardening — securityContext + NetworkPolicy, chart 0.2.0 (2026-12-08)

Requested together with the 01prod upgrade (cutover to the synced chart): add
container security contexts and NetworkPolicies to the nlp-service chart.

### 8.1 Findings from the live clusters (2026-12-08)

- 01prod and 01dev both run **RKE2 + Calico** (helm-installed) — NetworkPolicy
  is enforced on both.
- **No in-cluster ingress controller exists on either cluster.** Both DNS
  names (`nlp-service.ai-lab-aws.eea.europa.eu`,
  `nlp-internal.ai-lab-aws.eea.europa.eu`) resolve to **10.50.7.58**, the
  `elastic-lb` LoadBalancer VIP (MetalLB, pool `01prod-pool`, L2 mode). The
  in-cluster Ingress object (incl. its `whitelist-source-range` annotation and
  the `scrubber-app-service:80` backend override) is vestigial — kept in the
  chart for portability, no controller applies it.
- MetalLB L2 forwards with the **original client source IP preserved**, so
  LB clients appear as their own internal (RFC1918) IPs.
- Pod labels (egress peers): es-master pods `app: es-master`; airflow
  webserver pods `app.kubernetes.io/component: airflow-webserver`;
  nlp pods `app.kubernetes.io/name: nlp-service` + component label.
- Scrubber `airflow_internal` host routing →
  `airflow-indexer-es8-airflow-indexer-es8-airflow-webserver:8080` (egress
  rule needed); default/`es_internal` routing → `es-master:9200`.
- In 01prod nothing routes to `nlp-searchlib:8000` (all user traffic goes
  through the scrubber VIPs); the 8000 allow list (this namespace +
  ingress-controller pods) covers dev/other environments and internal
  service-to-service callers.
- **The internal MetalLB LB stays exactly as it is** (owner constraint): no
  Service/VIP changes from this work. The chart creates none, and the
  scrubber netpol ingress allows clients by RFC1918 source ipBlocks (L2
  preserves source IPs), so the existing VIPs keep working untouched.
- **No pod-to-internet egress on either cluster (verified 2026-12-08 from
  netpol-free test pods):** DNS resolves (Fastly/AWS names), but TCP 443 to
  external IPs (alpine CDN, rubygems.org, S3, docker.io) times out on both
  01prod and 01dev. Image pulls still work (node-side, different path).
  Consequence: a pod whose *startup* needs the internet (the scrubber:
  `apk add build-base` + `bundle install` at container start) cannot boot
  fresh today on either cluster. (Container image pulls still succeed —
  node-side registry access is a different path than pod egress.)
   Cluster-level egress gap — flag to ops; it also blocks any future
   multi-GB cache/model re-download from S3.
   **Correction (see §8.5):** the scrubber running in 01prod is a
   gem-baked image — no `apk`/`bundle` at startup — so this gap does NOT
   block it. Only the 01dev variant (ruby:3.2-alpine) needs egress at boot.

### 8.2 What changed (chart 0.2.0)

1. `templates/networkpolicy.yaml` (new, gated on `networkPolicy.enabled`,
   default **false**):
   - `nlp-searchlib`: ingress 8000 from this namespace + ingress-controller
     pods; egress DNS, es-master:9200, tika:9998, 443/any (cache + models).
   - `tika`: ingress 9998 from nlp-searchlib pods only; egress DNS only.
   - `rsync`: deny-all ingress (interactive utility; kubectl exec is
     node-local and unaffected); egress unrestricted.
   - `scrubber-app` (rendered when `scrubber.enabled`): ingress 9292 from
     this namespace, ingress-controller pods, and RFC1918 ipBlocks
     (`networkPolicy.internalRanges`) for the MetalLB VIP clients; egress
     DNS, es-master:9200, airflow-webserver:8080 (the gem-baked image is a
      pure proxy — no 443/anywhere; that rule belonged to the old
      runtime-install variant).
 2. Container hardening (`securityContext.*`, default **enabled: true**):
    baseline always rendered (runAsNonRoot=false, allowPrivilegeEscalation=
    false, writable rootfs) + when enabled: pod seccomp
    `RuntimeDefault` and `capabilities: drop [ALL]` on every container
    (nlp-searchlib incl. cache-setup init, tika, rsync, scrubber).
    runAsNonRoot stays false — the images ship no non-root user; flipping
    needs rebuilt images (separate task). `readOnlyRootFilesystem` offered
    (default false — the images write to /tmp and break read-only).
    `securityContext.components.<name>` (default true) opts one component
    out of the full layer — a spec change rolls the pod, so a component
    that cannot boot fresh in the target environment stays on the baseline
    (see the scrubber below). Note: the gate uses `hasKey`, not
    `| default true` (sprig treats explicit `false` as empty).
  3. `values.01prod.yaml` (on disk, gitignored): `networkPolicy.enabled: true`,
     `securityContext.enabled: true` (all four components take the full
     layer — the earlier `components.scrubber: false` opt-out was based on a
     wrong assumption and was removed, §8.5), and
     `nlpSearchlib.cacheSetup.skipIfPresent: true` (the cache PVC outlives
     pod restarts; avoids re-pulling the multi-GB archive on every roll).
4. `questions.yaml`: Security group (netpol/secctx toggles).
5. Chart 0.1.0 → 0.2.0 (appVersion unchanged, v0.0.63).

### 8.3 Verification (2026-12-08)

- `helm lint` 0 failures; `helm template` checked with netpol/secctx on,
  off, and with `components.scrubber: false` (scrubber renders baseline
  only, no seccomp/cap-drop; the other three keep the full layer).
- 01prod server-side dry-run with values.01prod.yaml: PASSED (all four
  NetworkPolicies validated against the live API, would be rev 18).
- 01dev/ailab live rehearsal (release rev 4, netpol + secctx + scrubber
  enabled): all four NetworkPolicies applied; tika, rsync and nlp-searchlib
  rolled clean (cache-setup skipped the download: "Cache already present");
  the new scrubber pod crashloops at `apk add` (TLS error) because of the
  missing pod egress (§8.1) — expected; the old scrubber pod kept serving
  (RollingUpdate). Negative/positive connectivity tests are pending until
  the egress gap is understood (a netpol-free test pod showed the same
  timeouts, so the block is cluster-level, not from the policies).

### 8.4 Rollout notes

- Enabling `networkPolicy.enabled` does not roll pods (policy objects only),
  but starts restricting traffic. With the 01prod values,
  `securityContext.enabled: true` rolls **all four** pods (nlp-searchlib,
  tika, rsync, scrubber) — the scrubber now takes the full layer too (§8.5),
  and it is safe to roll because the baked image needs no egress at boot.
  Plan the cutover as a maintenance window anyway
  (searchlib roll = app restart).
- nlp-searchlib restart re-runs the cache-setup init; with
  `skipIfPresent: true` (01prod values) the existing cache volume is kept
  and no re-download happens.
- If a workload breaks after enabling the policies, the fix is to add the
  missing peer to `templates/networkpolicy.yaml` — nothing else changes.

### 8.5 Corrections found during the 01dev rehearsal (rev 4 → 6, 2026-12-08)

Three defects were found and fixed after the first rehearsal (rev 4):

1. **Scrubber implementation mismatch.** The chart shipped the
   ruby:3.2-alpine + runtime `apk`/`bundle` variant, but 01prod runs a
   **gem-baked** image: `eeacms/nlp-service:scrubber-v0.0.1`, command
   `bundle exec puma -p 9292 -e production config.ru`, workingDir `/app`,
   no configMap. The chart was corrected to match (values.yaml image,
   scrubber.yaml command/workingDir, configMap volume removed). The baked
   image needs no internet at boot, so the §8.1 egress gap is not a
   blocker for it — the `components.scrubber: false` opt-out (added on the
   wrong assumption) was removed from values.01prod.yaml.
2. **Pod-level seccomp was silently dropped.** The
   `nlp-service.podSecurityContext` helper rendered `seccompProfile:` at
   pod top level, missing the `securityContext:` key — the API server
   silently discarded the invalid field, so NO pod had a seccomp profile
   in any earlier render (the passing 01prod dry-run gave false comfort).
   Fixed in `_helpers.tpl`; all four deployments now render pod-level
   `securityContext.seccompProfile: RuntimeDefault` (verified by render).
3. **NetworkPolicy selectors were silently stripped.** The egress/ingress
   peer selectors were rendered as direct label maps
   (`podSelector: {app: es-master}`) — not a valid `LabelSelector` (which
   only accepts `matchLabels`/`matchExpressions`). On create the API server
   lenient-decoded and **dropped the unknown fields**, leaving
   `podSelector: {}` (allow-all) in the live objects, while `helm get
   manifest` still showed the intended labels — the divergence that looked
   like a cluster mutation mystery. `kubectl apply` of the same manifest
   fails loudly (strict decoding). Fixed by wrapping all three value-driven
   selectors in `matchLabels:` in the template; the live 01dev policies
   now match the rendered manifests byte-for-byte.

Final state after rev 6 (01dev/ailab): all four pods 1/1 Running with the
full layer (pod seccomp RuntimeDefault + cap drop ALL); e2e connectivity
verified — searchlib → tika:9998 and → elastic:9200 succeed (app loaded its
ES-backed stores at boot); unlabeled test pod → tika (pod IP and service)
is blocked (timeout); baked scrubber pod boots in ~50 s with no egress and
`/health` = `{"status":"healthy","proxy":"active"}`; the live-patched
`nodeSelector` pinning nlp-searchlib to `01dev-w13.pdmz.eea` survived the
helm 3-way merge (kept, see node issue above). 01prod server-side dry-run
with the final chart: PASSED (`pending-upgrade`).
