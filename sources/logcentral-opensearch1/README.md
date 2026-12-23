# Logcentral Opensearch 1

This Helm chart deploys Opensearch 1 for the Graylog centralized logging solution based on the Docker Compose template for Rancher 1.

## Security

The OpenSearch security plugin is on (`security.enabled`):

- **Users**: the REST API (port 9200) stays plain HTTP but needs a user and password; anonymous
  requests get 401. Two internal users, passwords generated (or `security.adminPassword` /
  `security.graylogPassword`), in Secret `logcentral-opensearch-credentials`:
  - `admin` (`admin-username` / `admin-password`): `all_access` and the security REST API;
  - `graylog` (`username` / `password`): every cluster and index permission, for Graylog.
    `logcentral-graylog` reads this Secret through `graylog.opensearch.auth.existingSecret`.
  The security index itself stays hidden from both.
- **Transport TLS** between the nodes, required by the plugin: cert-manager issues a self-signed CA
  (`logcentral-opensearch-ca`) and one node certificate (`logcentral-opensearch-certs`, CN
  `opensearch-node`, PKCS#8 key), both valid 10 years, from namespaced Issuers. cert-manager must be
  installed in the cluster; the pods wait for the Secret on the first install.
- **NetworkPolicy** (`networkPolicy`): only the OpenSearch nodes and the pods in
  `networkPolicy.clients` (default: `app.kubernetes.io/name: graylog`) can connect; clients only to 9200.
  Egress is limited to DNS (CoreDNS in `kube-system`) and the OpenSearch nodes (`extraEgress` for
  more, e.g. a snapshot target). The `opensearch-data` ingress is off by default, as the policy would
  block it.

### Outbound calls (OpenSearch as an HTTP proxy)

As with Elasticsearch's inference endpoints (removed from eeacms/elastic), some OpenSearch plugins
call a URL given through the API. Checked on 2.19:

| Feature | Default | Here |
|---------|---------|------|
| Notification channels (webhook, Slack, Chime, Teams): the test API POSTs anywhere and returns the response | open | `opensearch.notifications.core.http.host_deny_list: 0.0.0.0/0,::/0` |
| Legacy alerting destinations | open | `plugins.destination.host.deny_list: 0.0.0.0/0,::/0` |
| ML Commons connectors | AWS, OpenAI, Cohere, DeepSeek endpoints | `remote_inference.enabled: false`, no trusted endpoint, agents off |
| Geospatial ip2geo datasources | any public URL | `endpoint.denylist: 0.0.0.0/0,::/0` |
| SQL/PPL datasources | need a master key (unset) | `plugins.query.datasources.enabled: false` |
| Reindex from remote, URL repositories | blocked (`reindex.remote.allowlist`, `repositories.url.allowed_urls` empty) | unchanged |
| Cross-cluster connections | no node has the `remote_cluster_client` role | unchanged |

These are dynamic settings that a user with cluster permissions could change back, and other
plugins (e.g. security-analytics threat intel feeds) can fetch URLs too: the egress NetworkPolicy is
what actually blocks them all. SMTP notification channels are only stopped by it.

The security settings are environment variables of the nodes (`extraEnvs`), which win over
`opensearch.yml`: a deployed `config.opensearch.yml` that still contains
`plugins.security.disabled: true` does not turn security off (remove the line anyway).
The Secret names are fixed: one release of this chart per namespace.

### Turning security on for an existing cluster

The data stays, but a node with transport TLS cannot talk to one without it: the cluster is down
(searches fail, Graylog buffers incoming messages in its journal) from the first node restart until
all nodes run the new version and the security index exists.

1. Upgrade this release (Rancher: full values file, chart defaults merged with the deployed ones).
   The pods wait until cert-manager has written `logcentral-opensearch-certs`.
2. On the first start the nodes create the security index from Secret `logcentral-opensearch-security`
   (`Doc with id 'internalusers' ... is updated` in the logs). Until then requests get 503
   "OpenSearch Security not initialized". Check:
   ```sh
   P=$(kubectl -n <ns> get secret logcentral-opensearch-credentials -o jsonpath='{.data.admin-password}' | base64 -d)
   kubectl -n <ns> exec graylog-opensearch-master-0 -- curl -s -u "admin:$P" localhost:9200/_cluster/health
   ```
3. Upgrade the `logcentral-graylog` release (it now reads the credentials), then restart Graylog,
   since only the OpenSearch Secret changed: `kubectl -n <ns> rollout restart sts <graylog release>`.

### Changing a password

The files in `logcentral-opensearch-security` are read only when the security index is created; a new
`security.*Password` afterwards changes the Secrets but not OpenSearch. Change it in OpenSearch first,
as admin (`P` as above), then in the values:

```sh
kubectl -n <ns> exec graylog-opensearch-master-0 -- curl -s -u "admin:$P" -XPUT \
  localhost:9200/_plugins/_security/api/internalusers/graylog -H 'Content-Type: application/json' \
  -d '{"password": "<new password>", "description": "Graylog server"}'
```

(PUT replaces the user; the role mapping stays. PATCH on `/password` fails, as only the hash is
stored.) Graylog gets 401 from this moment: set `security.graylogPassword` to the new password, upgrade
this release, upgrade logcentral-graylog and restart Graylog right away (it buffers in its journal
meanwhile). For `admin`: `.../internalusers/admin` and `security.adminPassword`.

To re-create the security index from the files (e.g. admin password lost): run the nodes once with
`DISABLE_SECURITY_PLUGIN=true` (no authentication), delete the index `.opendistro_security`, and
upgrade back. Same downtime as turning security on.

## Pod security

Master and data pods run as uid 1000 (non-root), without privilege escalation, capabilities or a
service account token, with seccomp `RuntimeDefault` and a read-only root filesystem. OpenSearch
writes to its data volume and to emptyDirs: `/tmp`, `logs` (GC log) and `config`. The `config-dir`
init container copies the image's config directory there (OpenSearch creates `opensearch.keystore`
in it at start); `opensearch.yml`, the security files and the certificates are mounted over it.
When overriding `extraVolumes`, `extraVolumeMounts` or `extraInitContainers`, keep these.

The `fsgroup-volume` init container, which ran as root to chown the data volume, is off
(`persistence.enableInitChown: false`). Existing data already belongs to uid 1000, `fsGroup` sets it
on volume types that support it, and nfs-client volumes are mode 0777. On another storage class
whose new volumes are owned by root, turn it back on for the first start.

## Disk watermarks

Set in `opensearch-master.extraEnvs` (only the master node uses them), defaults:

| Setting | Default | Above it |
|---------|---------|----------|
| `cluster.routing.allocation.disk.watermark.low` | 93% | no new replicas on that node |
| `cluster.routing.allocation.disk.watermark.high` | 98% | shards move away, new indices are refused |
| `cluster.routing.allocation.disk.watermark.flood_stage` | 99% | indices become read-only: Graylog cannot write until the disk is back under `high` |

Changing them restarts the master pod (about a minute without a cluster manager).

Values set through the API (`PUT _cluster/settings`, persistent or transient) win over these. After
the release with these values is running, remove the API ones so the chart's apply, as admin, from a
pod of the cluster:

```sh
curl -u "admin:$PASSWORD" -X PUT -H 'Content-Type: application/json' localhost:9200/_cluster/settings -d '
{"persistent": {"cluster.routing.allocation.disk.watermark.low": null,
                "cluster.routing.allocation.disk.watermark.high": null,
                "cluster.routing.allocation.disk.watermark.flood_stage": null}}'
curl -u "admin:$PASSWORD" "localhost:9200/_cluster/settings?include_defaults=true&flat_settings=true" | grep -o '"cluster.routing.allocation.disk.watermark[^,]*'
```

Do not remove them before: without any value OpenSearch falls back to 85/90/95%.

## Releases

### Version 4.0.1 - 23 December 2026
- Add security hardening [valentinab25 - [`12e06b7db`](https://github.com/eea/helm-charts/commit/12e06b7dbb3b5e4862627d4e0578b03a70a60569)]

### Version 4.0.0 - 22 December 2026
- Upgrade version, enable security, add netsecpol [valentinab25 - [`1f4841ffe`](https://github.com/eea/helm-charts/commit/1f4841ffe2cd5f14dbbeb2217e608f9e3dca0095)]

### Version 3.1.1 - 06 October 2026
- fix warning [valentinab25 - [`bb8f9042`](https://github.com/eea/helm-charts/commit/bb8f9042961eabc186ebbe939dbd55ecee23ff14)]

### Version 3.1.0 - 06 October 2026
- Upgrade to v2 [valentinab25 - [`670ddccb`](https://github.com/eea/helm-charts/commit/670ddccbdfe36735f76f024a03da16748a6fc7f0)]

### Version 3.0.1 - 04 September 2026
- Fix values file with new format [valentinab25 - [`fb03f7ea`](https://github.com/eea/helm-charts/commit/fb03f7eac3f715628cd0976a49ab058e00cae1f9)]

### Version 3.0.0 - 04 September 2026
- Upgrade to 1.3.20, helm chart 1.35.1 [valentinab25 - [`f3cecc35`](https://github.com/eea/helm-charts/commit/f3cecc358ba63eabc3ba245b073ce04ab069ab11)]
