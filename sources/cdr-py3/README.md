# Reportnet CDR on python 3

The Central Data Repository is part of the Reportnet architecture. The Central Data Repository is like a bookshelf, with data reports on the environment as submitted to international clients.

This chart is almost configured for production use.

## Pod security

- `podSecurityContext` / `securityContext` apply to the Zope instances and the
  cron jobs: RuntimeDefault seccomp, non-root 1000:1000 (the image user
  `zope-www`), no privilege escalation, all capabilities dropped, no service
  account token. No fsGroup (the kubelet would chown the zip cache PVC); the blob cache emptyDir is writable by every user.
- Read-only root filesystem: the entrypoint's generated configuration and
  Zope's clienthome go to emptyDirs on `/opt/zope/etc` (the image's files copied
  in first by the `zope-etc` init container, as the Zope user) and
  `/opt/zope/var`, in the instances and in the cron jobs that run Zope code.
  Measured with the 6.3-16 images, read-only, in the paths tested (startup,
  ZEO with shared and cached blobs, the zip cache, Beaker sessions in Valkey,
  ZMI uploads, `zconsole run`): nothing else is written outside these, `/tmp`
  and the data volumes. `/tmp` is each pod's own emptyDir (`instance.tmpSizeLimit`, default 4Gi;
  past it the kubelet evicts the pod), no longer one ReadWriteMany PVC shared by
  every replica: one pod's spooled uploads cannot fill the others' `/tmp`. The
  old PVC `<fullname>-tmpdir-storage` is kept on upgrade (`resource-policy:
  keep`) and unused; delete it once the new pods run. An image that does not compile its translations
  at build only logs a warning per missing `.mo` file. The entrypoint's
  `inituser` (with `ZOPE_ADMIN_PASSWORD`, which the chart does not set) needs a
  base image that skips it on a read-only filesystem.

## Network Security Policies

This Helm chart deploys Kubernetes Network Policies to enhance the security of the CDR application. Every workload has its own policy, on by default, restricting both its ingress and its egress: network traffic is only allowed if explicitly permitted.

**Key Network Policy Configurations:**

*   **Instance Pod Policy (`instance-netsecpol.yaml`, `instance.networkPolicy`):** Applies to the Zope instances and to the cron jobs that run Zope code (pods labelled `app.kubernetes.io/component: zope` or `cron`).
    *   **Ingress:** only from the Varnish pods of the release (`app.kubernetes.io/component: cache`) on `instance.port`. The Ingress and the HTTPRoute route to Varnish, never to the instance service. More peers can be added with `instance.networkPolicy.ingress.extraFrom`. The `helm test` pods (labelled `app.kubernetes.io/component: test`) are admitted by no policy: to run `helm test`, add `test` to `extraFrom` (as a podSelector) and to the `networkPolicy.allowedComponents` of `zeoserver`, `local-converters`, `clamav` and `varnish`.
    *   **Egress (built in):** DNS (any pod of `kube-system`, or the pods of `global.clusterDnsPodSelector`; UDP/TCP 53), ZEO (8100), Varnish (PURGE, 8080), local-converters (5000), ClamAV (3310), memcached (11211) and Valkey (6379) when enabled, RabbitMQ (`instance.env.rabbitmqPort`, when `instance.env.rabbitmqEnabled`) to any pod of `instance.networkPolicy.rabbitmq.namespace` (empty = the release namespace). Outside the cluster: the destinations `externalEgress.pods.zope` names (see "Egress outside the cluster" below), and the ingress controllers' namespaces for sites served by this cluster (`instance.networkPolicy.egress.ingressControllers`).
    *   **`global.clusterCidrs`** (shared with the subcharts; default `10.42.0.0/16`, `10.43.0.0/16`, `169.254.0.0/16`: pods, services, link-local/metadata) are added to the `except` list of every ipBlock of the chart that contains them: the `ipBlockRules`. In-cluster peers must be allowed with selectors (built-in rules or `rawRules`), not with an ipBlock.

    Extra egress rules can be added in two ways:

    1. Using `ipBlockRules`: IP-based rules with specific ports for each CIDR block. The `global.clusterCidrs` inside the block are excepted automatically; a rule may list more in its own `except`:
    ```yaml
    instance:
      networkPolicy:
        egress:
          ipBlockRules:
            - cidr: 0.0.0.0/0     # e.g. HTTPS to anywhere outside the cluster
              ports:
                - protocol: TCP
                  port: 636
                - protocol: TCP
                  port: 443
            - cidr: 198.51.100.0/24  # Another network
              except:
                - 198.51.100.128/25
              ports:
                - protocol: TCP
                  port: 5432    # PostgreSQL
    ```

    2. Using `rawRules`: For more complex scenarios, define individual egress rules using the full power of Kubernetes NetworkPolicy `to` specifications (rendered as given, no automatic `except`):
    ```yaml
    instance:
      networkPolicy:
        egress:
          rawRules:
            - to:
                - namespaceSelector:
                    matchLabels:
                      kubernetes.io/metadata.name: other-namespace
                  podSelector:
                    matchLabels:
                      app.kubernetes.io/name: service-name
              ports:
                - port: 8080
                  protocol: TCP
    ```

*   **Zeopack Cron Job Policy (`cron-zeopack-netsecpol.yaml`):** The zeopack cron job (pods labelled `app.kubernetes.io/component: cron-zeopack`) runs no Zope code: no ingress; egress to DNS and to the ZEO pods on 8100 only. Rendered under the same condition as the instance policy, whether or not the cron job is enabled.

*   **Webforms Proxy Policy (`webforms-proxy.yaml`, `webformsNetworkPolicy`):** In on 8080 only from `webformsNetworkPolicy.ingressFrom` (default: the `kube-system` and `traefik-system` namespaces, i.e. RKE2's ingress-nginx and the Traefik gateway; each entry is a NetworkPolicy peer, so a `podSelector` on the `kube-system` one narrows it to the controller pods where their labels were checked (RKE2: `app.kubernetes.io/name: rke2-ingress-nginx`; a selector that matches no pod blocks the site)); out to DNS, to their upstream host's address (`externalEgress.pods.webforms-proxy`) and to the ingress controllers, for an upstream served by this cluster (`instance.networkPolicy.egress.ingressControllers`).

*   **memcached and Valkey Policies:** In only from the Zope instances and the cron jobs that run Zope code (plus `memcached.networkPolicy.extraFrom` / `valkey.networkPolicy.extraFrom`); no egress.

*   **Subchart Policies (ZEO, Varnish, local-converters, ClamAV):** Each subchart admits the pods of the release whose `app.kubernetes.io/component` is listed in its `networkPolicy.allowedComponents` (ZEO: `zope`, `cron`, `cron-zeopack`; the others: `zope`, `cron`). Varnish also admits `varnish.networkPolicy.ingressFrom` (the `kube-system` and `traefik-system` namespaces; each entry is a NetworkPolicy peer, so a `podSelector` on the `kube-system` one narrows it to the controller pods where their labels were checked (RKE2: `app.kubernetes.io/name: rke2-ingress-nginx`; a selector that matches no pod blocks the site)) and takes `varnish.networkPolicy.additionalIngress` / `additionalEgress` for custom rules.


**Modifying Network Policies:**

To customize the network policies, modify the `instance.networkPolicy` and `varnish.networkPolicy` sections within your `values.yaml` file.  Refer to the Kubernetes Network Policy documentation for details on how to define rules using `ipBlock`, `namespaceSelector`, `podSelector`, ports, and protocols.

## Shared Blob Storage

By default, every Zope instance pod streams blobs over the ZEO wire and caches
them locally in a per-pod `emptyDir` (`instance.env.blobStorageCacheVolumeEnabled`).
For deployments where the cluster has a `ReadWriteMany` storage class available
(e.g. `nfs-client` via `nfs-subdir-external-provisioner`), the chart can instead
have the **ZEO server's own PVC** be `ReadWriteMany` and have every instance
pod mount that same PVC at `/opt/zope/var/blobstorage` (subPath: `blobstorage`).
The base image's entrypoint sets `shared-blob-dir on` in `zodb.conf` so Zope
clients read blobs directly off the shared filesystem instead of streaming.


### Values

```yaml
zeoserver:
  accessMode: ReadWriteMany              # rn-zeoserver default: ReadWriteOnce; must be RWX

instance:
  env:
    zeoSharedBlobDir: "on"               # image default: "off"
    blobStorageCacheVolumeEnabled: false # mutually exclusive with shared mode
```

Constraints (enforced via `helm template`-time fail-fast):

- `instance.env.zeoSharedBlobDir: on` requires `zeoserver.accessMode: ReadWriteMany`.
- `instance.env.zeoSharedBlobDir: on` requires `instance.env.blobStorageCacheVolumeEnabled: false`.
- `instance.env.zeoSharedBlobDir: on` requires `zeoserver.zeoUid: 1000` and
  `zeoserver.zeoGid: 1000` (the instance pod's hardcoded UID). The ZEO server
  and instance pods share the same filesystem, so their UIDs must match.

When `zeoSharedBlobDir: on`, the instance Deployment mounts the StatefulSet's
PVC by computed name: `<zeoserver.storageName>-<Release.Name>-zeoserver-0`.

### Enabling on a fresh deployment

If you're deploying for the first time:

1. Set the values above before the first `helm install`.
2. Make sure your storage class supports `ReadWriteMany` (the chart only
   declares the access mode; the cluster must back it).


## LDAP cache (memcached)

The Zope instances use memcached as a backend cache for LDAP lookups via the
`LDAP_MEMCACHED_SERVERS` env var (comma-separated `host:port`). To deploy an
in-cluster memcached and wire it up:

```yaml
memcached:
  enabled: true                          # deploys memcached + Service on TCP/11211

instance:
  env:
    ldapMemcachedServers: "cdr-py3-memcached:11211"
```

When `ldapMemcachedServers` is empty the env var is omitted entirely.

### Egress outside the cluster (`externalEgress`)

A NetworkPolicy matches addresses and ports, never host names. `externalEgress.destinations`
lists the outside destinations, each with the hosts it stands for, its ports and
who calls it, and `externalEgress.pods` says which pods may reach which ones:
`templates/external-egress-netsecpol.yaml` renders one extra NetworkPolicy per
pod (`<release>-<pod>-outside`, a commented rule per destination). The pods'
own policies no longer allow anywhere outside the cluster.

Two modes, `externalEgress.restricted`:

- **`false` (the default)**: each listed pod may reach anywhere outside the
  cluster (`0.0.0.0/0` except `global.clusterCidrs`), on the ports of its
  destinations. The `cidrs` are not used; a moved host or a new one on the same
  port keeps working. This is as open as before the list existed, per port.
- **`true`**: only the `cidrs` and ports of the pod's destinations. Turn it on
  per deployment (`externalEgress: {restricted: true}` in its values file),
  after `scripts/check-egress.py` passes there, on a dev or test deployment
  first.

The chart has no hosts and no addresses: it is public. Each destination names
a service, with its ports and what calls it; each deployment sets every
destination's `hosts` and `cidrs` in its egress values file
(`values-<env>-egress.yaml`, passed with `-f`). The addresses are needed only
restricted, where the render fails while a destination a pod lists has none;
the hosts are rendered as comments and checked against the webforms settings;
`scripts/check-egress.py` needs both.

Destinations are named after the service they reach, and each pod's list in
`values.yaml` is the same for every deployment: a deployment sets hosts and
addresses, never a pod's `destinations` list. A list in a deployment's values
replaces the chart's whole list (Helm merges maps, not lists), so a destination
the chart adds later would not reach that deployment; `scripts/check-egress.py`
warns about such a list. Several destinations may share one address (one
front proxy serves many sites): each still names its own hosts.

Each pod entry has `ownPolicy`, the values path of the switch of the pod's own
NetworkPolicy (e.g. `instance.networkPolicy.enabled`): while that is off, its
`-outside` policy is not rendered, since it would then be the pod's only egress
policy and cut it off from DNS and the cluster. Its `podSelector` must select
the same pods as the pod's own policy, never pods that have none (such as the
`helm test` pods).

| Destination | Ports | Used by |
|---|---|---|
| `site` | 443 | Zope: its `webq_url` |
| `webforms` | 443 | Zope and the webforms proxy (its upstream) |
| `converters` | 443 | Zope: QA, remote conversions, QA result files |
| `eea-rod` | 443 | Zope: ROD (obligations, countries) |
| `eea-cr` | 443 | Zope: the CR ping on release |
| `eea-uns` | 80, 443 | Zope: UNS notifications |
| `eea-discomap` | 443 | Zope: FME conversions |
| `eionet-ldap` | 636 | Zope: users and groups |
| `eea-dd` | 80, 443 | Zope: the Data Dictionary (schemas, vocabularies). An address, like `eea-sentry` |
| `eea-sentry` | 443 | Zope: error reports (its Sentry DSN). See below on why it is an address |

The webforms proxies' upstreams (`webforms[].upstream.host`, enabled ones)
are checked at render time: the render fails while one uses a port none of
the proxy's destinations has (it would be blocked) or, with `restricted`, a
host none of them lists. Changing a deployment's upstream therefore needs the
`webforms` destination's hosts and cidrs changed in its egress values too.

Several EEA sites share one front proxy address, so
allowing it reaches every site behind it: restricted is narrower than
"anywhere", not exact.

The pods with a list: `zope` (the instances and the Zope cron jobs) and `webforms-proxy`.

Not in it, on purpose: the in-cluster services (selectors in each
pod's own policy), ClamAV's signature updates (`database.clamav.net` is on
Cloudflare: the clamav subchart keeps HTTPS to anywhere) and the legacy
REST QA applications on a discomap test host (http).

The list was derived from configuration on 2026-12-11, not measured: the values
files of every deployment, the CDR and BDR Data.fs (Applications,
ReportekEngine, acl_users, Converters) and the outbound calls in
Products.Reportek.
Restricted, if a host moves, its connections hang until they time out: check
with `scripts/check-egress.py` (below) and update `cidrs` in the deployment's
egress values file.

#### Keeping the list current

The `hosts` of each destination are the source of truth; `cidrs` is what they
resolved to. Two things make it go stale:

- **An EEA service moves to another address.** Restricted, its connections
  hang until they time out. Before turning `restricted` on, before every upgrade
  of a restricted deployment, and whenever something hangs, run (read-only):

  ```sh
  scripts/check-egress.py -r <release> -n <namespace> \
      -f values-<env>-egress.yaml -f values-<env>.yaml -f values-<env>-secrets.yaml
  ```

  It renders this deployment's `-outside` policies with the same values files
  you deploy with, resolves every host with the cluster's DNS in a temporary
  pod it creates in the namespace and removes on exit (busybox by default,
  `--image`; not root, no service account token, read-only, all capabilities
  dropped, it stops by itself after 10 minutes), and reports `MOVED` (a host
  resolves outside its destination's cidrs), `UNUSED` (a cidr no host resolves
  to), `NO DNS`, and `NO CIDRS` / `NO HOSTS` (the values file with the
  addresses missing?). Exit 0: all match; 1: update
  `externalEgress.destinations`; 2: the check failed. Hosts outside the
  destinations (the script's `EXTRA_HOSTS` list, public names only, and any
  `--host`, repeatable, for internal ones) are resolved too and reported with
  the destination that covers them, or with a values snippet to add one;
  they do not change the exit status. `--zope` resolves in a running Zope pod
  instead (`kubectl exec`), `--pod` in another pod, `--local` on your machine
  (EEA network only; internal names may resolve only in the cluster).
  `--annotate values-<env>-egress.yaml` (with all the `-f` files of the
  deployment: they decide what is rendered, so it refuses to run without
  `values-<env>.yaml`) checks
  nothing and needs no cluster: it writes each destination's hosts, as this
  deployment renders them, as a comment on the destination's line in that
  file (`eea-rod:  # <its hosts>`), so the addresses can be
  read with their names. Run it after changing `hosts`.
  `scripts/` is not packaged with the chart.
- **Zope gets a new outside dependency**: a new QA, FME or REST application in
  the ZMI, a new ReportekEngine URL, a new environment variable with a URL.
  Whoever adds it adds the service in the chart's `values.yaml`: a new
  destination named after it (its hosts and ports), listed on the pod in
  `externalEgress.pods`; then its address (`getent hosts <host>`) in every
  deployment's `values-<env>-egress.yaml` (a restricted render fails
  without it), and runs the check. Never in a deployment's own pod list.

### Calling a site served by this cluster (`instance.networkPolicy.egress.ingressControllers`)

Zope may call public hostnames that this cluster's own ingress serves: the
site itself, and on the production cluster the
EEA sites behind the front address that is its own load balancer (the
converters, CR, the test webforms; measured on a test deployment, 2026-12-14). Such a connection is forwarded
to an ingress-controller pod before the NetworkPolicy is checked, so neither an
ipBlock for that address (restricted) nor `0.0.0.0/0` with the
`global.clusterCidrs` exclusion (relaxed) lets it through: it times out. This
rule allows the controllers' namespaces instead, each entry on its own `ports`
(default 80, 443). Because the policy sees the connection after the DNAT, these
are the controllers' **container** ports: `kube-system` (RKE2 ingress-nginx) 80,
443; `traefik-system` (Traefik) 8000, 8443, its `web` and `websecure`
entrypoints, not 80/443. Set it to `[]` to disallow.

Which rule a host needs depends on its address *inside the cluster*. Compare
what the host resolves to there (`scripts/check-egress.py --host <host>` prints
it) with this cluster's ingress load balancer address (what the deployment's
own hostname resolves to there): the same address, this rule; another address,
an `externalEgress` destination with that address. Sentry is the example of
the second case: it was assumed to be served by each cluster, but on the dev
cluster its address is not the load balancer's, and it is now a destination
(`eea-sentry`). Without the right rule, the connection times out either way.

Each entry is a NetworkPolicy peer: add a `podSelector` to allow only the
controller pods instead of their whole namespace, where their labels are known
on the cluster (RKE2's ingress-nginx: `app.kubernetes.io/name:
rke2-ingress-nginx`). A selector that matches no pod blocks these calls.

Other pods that call such sites get the same rules with
`externalEgress.pods.<pod>.ingressControllers: true`: on by default for the webforms proxies (their upstream, the test webforms on the production cluster).

### DNS (`global.clusterDnsPodSelector`)

Every pod with an egress policy may resolve names: by default it reaches any pod
of the `kube-system` namespace on port 53 (UDP and TCP). `global.clusterDnsPodSelector`
narrows that to the DNS pods, with a label selector:

```yaml
global:
  clusterDnsPodSelector:
    matchExpressions:
      - key: k8s-app
        operator: In
        values: [kube-dns, coredns]
```

The labels differ between distributions, and a selector that matches no pod
breaks name resolution for the whole release: set it only where it was checked
on the cluster (an egress policy with the selector, and the same policy with a
label no pod has as the control). Empty (`{}`, the default): any pod of
`kube-system`. Helm passes `global` to the subcharts: rn-clamav (>= 1.0.4)
and rn-varnish (>= 0.10.4) apply it too.

### Response headers and Content-Security-Policy (`ingress`)

The ingress (nginx, or the Gateway API HTTPRoutes) sets the site's security
headers on every response:

*   **`ingress.responseHeaders`:** the headers added (`name`, `value`), the
    Content-Security-Policy among them. A deployment that sets the list
    replaces it whole. The Content-Security-Policy is added (nginx
    `add_header … always`, Gateway API `add`), next to any policy of the
    backend (browsers enforce each); the others are set.
*   **`ingress.removeResponseHeaders`:** the headers removed before the
    response reaches the client, because they tell what runs behind the site.
    Default `X-Powered-By`, `X-Url`, `X-Backend`, `Via`; `[]` removes none.
*   **`ingress.cspReportUri`:** where browsers send the policy's violation
    reports, a Sentry project's security endpoint
    (`https://<sentry>/api/<project>/security/?sentry_key=<public key>`). The
    chart adds `report-uri` and `report-to csp-endpoint` to the policy and a
    `Reporting-Endpoints` header. Keep it in the secrets file, with a client
    key of its own: reports can be numerous, and a key shared with the
    application would use up its rate limit. Empty (the default): no reports,
    unless `cspReportSentryDSN`.
*   **`ingress.cspReportSentryDSN`:** `true`, with `cspReportUri` empty, sends
    the reports to Zope's Sentry project, the endpoint derived from
    `instance.env.sentryDSN`. The render fails if that DSN is missing or not a
    Sentry DSN, and it cannot be used with `instance.existingSecret` (the DSN is
    not in the values then).

### Valkey password (`valkey.auth`)

On by default (rendering fails without a password). With
`valkey.auth.enabled: true`, Valkey requires a password
(`--requirepass`) and Zope gets it as `REDIS_PASSWORD` from the Secret;
Products.Reportek adds it to `REDIS_URL`, which stays without it (and logs the
URL with the password masked). Without `REDIS_PASSWORD`, Zope connects as
before. The password comes from `valkey.auth.password` in the secrets values
file (no whitespace; e.g. `openssl rand -hex 32`) or from
`valkey.auth.existingSecret` (key `valkey.auth.existingSecretKey`, default
`password`). Turn it on only with a Products.Reportek release that reads
`REDIS_PASSWORD`: an older one would connect without the password and lose its
sessions.

## Values files and secrets

Each environment is deployed with three values files, on top of this chart's
`values.yaml` (which Helm loads by itself):

- `values-<env>-egress.yaml`: everything about the environment's egress
  outside the cluster: the hosts and addresses (`cidrs`) of every
  `externalEgress` destination, for that environment's cluster. Private: the
  chart is public and has neither. Required while
  `externalEgress.restricted` is true (the render fails without the
  addresses), and read by `scripts/check-egress.py`.
- `values-<env>.yaml`: the environment's settings (hostnames, resources,
  RabbitMQ namespace, ...). No credentials.
- `values-<env>-secrets.yaml`: the credentials only, kept out of version control
  and readable only by its owner (`chmod 600`).

In this order, the secrets file last so that its values win:

```sh
helm upgrade --install <release> ./cdr-py3 -n <namespace> \
  -f values-<env>-egress.yaml -f values-<env>.yaml -f values-<env>-secrets.yaml
```

The secrets file holds the values below, unless `instance.existingSecret` names a
Secret created out-of-band with the keys `SESSION_SECRET`, `RABBITMQ_PASS` and
`SENTRY_DSN` (the credentials then never pass through Helm values or release
history):

```yaml
instance:
  env:
    sessionSecret: "..."   # SESSION_SECRET (long random value, per environment)
    rabbitmqPass: "..."    # RABBITMQ_PASS
    sentryDSN: "..."       # SENTRY_DSN (contains the Sentry key)
ingress:
  cspReportUri: "..."      # optional: the CSP reports' Sentry endpoint, with a
                           # client key of its own (see "Response headers")
```

`instance.env.sessionSecret` is required (unless `instance.existingSecret` is set): without the secrets file, rendering
fails with "instance.env.sessionSecret is required". `rabbitmqPass` and
`sentryDSN` are not checked (an empty `sentryDSN` disables Sentry), so they would
silently be empty if missing from the file. Always pass the secrets file.

Keep only maps in the secrets file. Helm merges maps across values files but
replaces lists, so a list (with a credential inside or not) cannot be split
between the two files.

## Releases

### Version 1.3.5 - 30 December 2026
- Automated release of [eeacms/reportek-cdr:6.4-7](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`6b39735f5`](https://github.com/eea/helm-charts/commit/6b39735f5d4189a64deda4de97fcfb6faa696cb0)]

### Version 1.3.4 - 30 December 2026
- Automated release of [eeacms/reportek-cdr:6.4-6](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`7e138d8e4`](https://github.com/eea/helm-charts/commit/7e138d8e4077bf9ec5c52c89177cc92a1563aacf)]

### Version 1.3.3 - 28 December 2026
- Automated release of [eeacms/reportek-cdr:6.4-5](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`c6c0d66cc`](https://github.com/eea/helm-charts/commit/c6c0d66cc4832b617c0c685f02eff382cc85ad1f)]

### Version 1.3.2 - 23 December 2026
- Automated release of [eeacms/reportek-cdr:6.4-4](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`f01a4ba96`](https://github.com/eea/helm-charts/commit/f01a4ba96c16139062a869a027f074b3b6c7e40f)]

### Version 1.3.1 - 22 December 2026
- valkey.auth: a new password (or another existingSecret / key) restarts Valkey and the Zope instances together (checksum/valkey-auth on both pod templates); before, neither restarted, and a Zope restart alone left it with the new password while Valkey kept the old one [Olimpiu Rob - [`6726d60ee`](https://github.com/eea/helm-charts/commit/6726d60ee7349ad8b58598caaaeb98b049e44b77)]

### Version 1.3.0 - 21 December 2026
- externalEgress: destinations named per service (adds eea-dd, eea-sentry); hosts and addresses moved to each deployment's egress values file; pods' destination lists fixed in the chart; check-egress.py warns about overridden lists [Olimpiu Rob - [`6ea6e86d8`](https://github.com/eea/helm-charts/commit/6ea6e86d8a4c9dc1f5359a90740c7ae889d293a2)]

### Version 1.2.1 - 18 December 2026
- Automated release of [eeacms/reportek-cdr:6.4-3](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`82e9c4226`](https://github.com/eea/helm-charts/commit/82e9c422670f5760b811fd7543b679f2522cd2d2)]

### Version 1.2.0 - 17 December 2026
- per-pod NetworkPolicies with pinned external egress, Valkey auth, emptyDir /tmp, configurable response headers and CSP reporting, subchart updates [Olimpiu Rob - [`bdbdf6414`](https://github.com/eea/helm-charts/commit/bdbdf6414dbeee5625dc75a9810f9ff1303280d4)]

### Version 1.1.10 - 17 December 2026
- Automated release of [eeacms/reportek-cdr:6.4-2](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`e0fbe77e0`](https://github.com/eea/helm-charts/commit/e0fbe77e015bb3aeb2e16f2667d9cf639dd01c9c)]

### Version 1.1.9 - 15 December 2026
- Automated release of [eeacms/reportek-cdr:6.4-1](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`3efe935d0`](https://github.com/eea/helm-charts/commit/3efe935d0291c34a901ed03614df28fdeddb493d)]

### Version 1.1.8 - 15 December 2026
- Automated release of [eeacms/reportek-cdr:6.3-18](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`40805df45`](https://github.com/eea/helm-charts/commit/40805df453d2e08249e98715e03d3c834111c6b7)]

### Version 1.1.7 - 14 December 2026
- Automated release of [eeacms/reportek-cdr:6.3-17](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`870cbf9f0`](https://github.com/eea/helm-charts/commit/870cbf9f07d449df778fe3aa8fb0aedf6a08b584)]

### Version 1.1.6 - 14 December 2026
- Read-only root filesystem for Zope: emptyDirs on /opt/zope/etc (filled by a zope-etc init container) and /opt/zope/var, in the instances and the cron jobs that run Zope code; cron-auto-cleanup uses zconsole run [Olimpiu Rob - [`f110f1460`](https://github.com/eea/helm-charts/commit/f110f14603430fca3b69bf2f4e2d40dcef7e9233)]

### Version 1.1.5 - 14 December 2026
- Egress to the ingress controllers on their container ports (Traefik 8000/8443, per-entry ports), also for the webforms proxy / Apache (externalEgress.pods.<pod>.ingressControllers): sites behind this cluster's own load balancer timed out. scripts/check-egress.py resolves with Zope's own Python in the pod (sh + getent as fallback) [Olimpiu Rob - [`e34a1e927`](https://github.com/eea/helm-charts/commit/e34a1e9275ceeef24ff1b3d84f40f3003d13e8a0)]

### Version 1.1.4 - 14 December 2026
- Added missing valkey auth support to cron jobs [Olimpiu Rob - [`1ea66d6ee`](https://github.com/eea/helm-charts/commit/1ea66d6eeaacdf8ff9c3d84598c4f1c688dd9f7a)]

### Version 1.1.3 - 14 December 2026
- Hardening: instance.existingSecret, Valkey password (valkey.auth; Zope gets REDIS_PASSWORD), Zope to sites behind this cluster's ingress (instance.networkPolicy.egress.ingressControllers), outside egress by destination (externalEgress; restricted false by default: anywhere on the destinations' ports; no addresses in the chart: deployments set the cidrs), publicHttp and the webforms proxy's HTTPS to anywhere replaced by it, scripts/check-egress.py (not packaged), measured/verified notes, X-XSS-Protection 0, Permissions-Policy instead of Feature-Policy, the site's response headers on the /webforms routes, subcharts rn-zeoserver 0.3.3, rn-varnish 0.10.3, rn-local-converters 0.1.17, rn-clamav 1.0.3 [Olimpiu Rob - [`7e7226b17`](https://github.com/eea/helm-charts/commit/7e7226b17d758bbd3db71315f4ce127ddd2d3f20)]

### Version 1.0.0 - 10 December 2026
- Security hardening: CSP added not set, REPORTEK_SITE_URL, clamavFailMode closed, non-root pods without SA tokens, tighter network policies, webforms TLS verify, fixed subchart conditions; bumped rn-zeoserver 0.3.1, rn-varnish 0.10.1, rn-clamav 1.0.1, rn-local-converters 0.1.15 [Olimpiu Rob - [`ccaf7eb5b`](https://github.com/eea/helm-charts/commit/ccaf7eb5b961bce74ed1655785c3195918eb3310)]

### Version 0.2.24 - 27 November 2026
- Added clamavFailMode env variable [Olimpiu Rob - [`24c6d77bc`](https://github.com/eea/helm-charts/commit/24c6d77bc6da53bdc7246c74c6c688215f32d390)]

### Version 0.2.23 - 27 November 2026
- Added zip upload related env variables [Olimpiu Rob - [`b602c4963`](https://github.com/eea/helm-charts/commit/b602c49639dd5eb3cb32564977999c76b31f4b42)]

### Version 0.2.22 - 26 November 2026
- Automated release of nginx:1.31.10 [Valentina Balan - [`f6de908c5`](https://github.com/eea/helm-charts/commit/f6de908c5f624fd78368f065fbfb5b9558cff5ad)]

### Version 0.2.21 - 19 November 2026
- Bumped webforms proxy image to nginx:1.31.9-alpine [Olimpiu Rob - [`b33913474`](https://github.com/eea/helm-charts/commit/b3391347419003b9201d1f23e7f921bd3ba81e63)]

### Version 0.2.20 - 18 November 2026
- Automated release of [eeacms/reportek-cdr:6.3-14](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`cb613a4f4`](https://github.com/eea/helm-charts/commit/cb613a4f42099cfcd6668a2d5ef6da316a9a37ec)]

### Version 0.2.19 - 17 November 2026
- Automated release of [eeacms/reportek-cdr:6.3-13](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`8e0933d1f`](https://github.com/eea/helm-charts/commit/8e0933d1f600dc6e4648936a4f6d88b86bb822f5)]

### Version 0.2.18 - 17 November 2026
- Automated release of [eeacms/reportek-cdr:6.3-12](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`b2dba23d0`](https://github.com/eea/helm-charts/commit/b2dba23d0ecb05f931b16b44fdb0051b00eff15a)]

### Version 0.2.17 - 16 November 2026
- Automated release of [eeacms/reportek-cdr:6.3-11](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`258b7aa55`](https://github.com/eea/helm-charts/commit/258b7aa5572821a149a6208232db31773798c776)]

### Version 0.2.16 - 16 November 2026
- Release of dependent chart rn-varnish:0.10.0 [EEA Jenkins - [`bb9927515`](https://github.com/eea/helm-charts/commit/bb9927515e01e9e60fd496331464602f631de21f)]

### Version 0.2.15 - 13 November 2026
- Automated release of [eeacms/reportek-cdr:6.3-9](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`754a3c5ce`](https://github.com/eea/helm-charts/commit/754a3c5ceadb831ad26309b5356fc66016b5113c)]

### Version 0.2.14 - 13 November 2026
- Automated release of [eeacms/reportek-cdr:6.3-8](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`f4da2b1cc`](https://github.com/eea/helm-charts/commit/f4da2b1cc21ac704d1e33f30bb74f109ceef8df0)]

### Version 0.2.13 - 13 November 2026
- Automated release of [eeacms/reportek-cdr:6.3-7](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`bd44f6de8`](https://github.com/eea/helm-charts/commit/bd44f6de809e3a1a4c68d1432a56de4d0658f8fe)]

### Version 0.2.12 - 12 November 2026
- Release of dependent chart rn-varnish:0.9.0 [EEA Jenkins - [`ec737ccee`](https://github.com/eea/helm-charts/commit/ec737cceeba67cc2cd74592047ac554439547029)]

### Version 0.2.11 - 11 November 2026
- Automated release of [eeacms/reportek-cdr:6.3-6](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`ba8052fcb`](https://github.com/eea/helm-charts/commit/ba8052fcb6e0878313553bdf540518a8561cc732)]

### Version 0.2.10 - 11 November 2026
- Updated varnish healthcheck [Olimpiu Rob - [`2d5db19dc`](https://github.com/eea/helm-charts/commit/2d5db19dc0e36eef8c309141087a8576a5e0bfdf)]

### Version 0.2.9 - 11 November 2026
- Release of dependent chart rn-varnish:0.8.0 [EEA Jenkins - [`4d0bd4923`](https://github.com/eea/helm-charts/commit/4d0bd4923bdf8a37dab3dfc05ef5bdb6410ed237)]

### Version 0.2.8 - 11 November 2026
- Added zodbCacheSize, zodbCacheSizeBytes and zopeSecurityPolicy envs [Olimpiu Rob - [`49c0dabb1`](https://github.com/eea/helm-charts/commit/49c0dabb1b29b04bbd8874fc03fefc1f7c2f9c7a)]

### Version 0.2.7 - 11 November 2026
- Automated release of [eeacms/reportek-cdr:6.3-5](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`57487a05b`](https://github.com/eea/helm-charts/commit/57487a05bf2df681c369fe4e39692d33c5c4b5c8)]

### Version 0.2.6 - 10 November 2026
- Release of dependent chart rn-varnish:0.7.0 [EEA Jenkins - [`1c7eb6c5b`](https://github.com/eea/helm-charts/commit/1c7eb6c5bc9b51066c4e4fab640ad94ef540dbcc)]

### Version 0.2.5 - 06 November 2026
- Automated release of [eeacms/reportek-cdr:6.3-4](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`d64b5e0c4`](https://github.com/eea/helm-charts/commit/d64b5e0c499371e197ea306898a8c41e4b0185fc)]

### Version 0.2.4 - 04 November 2026
- Automated release of [eeacms/reportek-cdr:6.3-3](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`50c6c440b`](https://github.com/eea/helm-charts/commit/50c6c440b2310c16246175a6ca05d9baa3d961b6)]

### Version 0.2.3 - 04 November 2026
- Automated release of [eeacms/reportek-cdr:6.3-2](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`b4393bc98`](https://github.com/eea/helm-charts/commit/b4393bc9828cf4fcdaadb94b5d31792b08b7c18c)]

### Version 0.2.2 - 03 November 2026
- Fallback to default zeoserver image tag in cronzeopack if not overriden [Olimpiu Rob - [`7f8263ba0`](https://github.com/eea/helm-charts/commit/7f8263ba099a19170310fe2abc77729569849fb2)]

### Version 0.2.1 - 03 November 2026
- Removed tag from zeoserver in values [Olimpiu Rob - [`acf59653c`](https://github.com/eea/helm-charts/commit/acf59653c68bf6cca932b7be6f2c7cff01a1fbf4)]

### Version 0.2.0 - 03 November 2026
- Updated rn-zeoserver to 0.3.0 [Olimpiu Rob - [`21474285c`](https://github.com/eea/helm-charts/commit/21474285c40613b1d166d4297c0f64ef714745d4)]

### Version 0.1.59 - 03 November 2026
- Automated release of [eeacms/reportek-cdr:6.3-1](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`44d6c66da`](https://github.com/eea/helm-charts/commit/44d6c66da44109392ebfdef3bf285b7161f0ea6b)]

### Version 0.1.58 - 02 November 2026
- Automated release of [eeacms/reportek-cdr:5.14-11](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`6dd17b033`](https://github.com/eea/helm-charts/commit/6dd17b033661a358ce593d8d371b1db76b10d2de)]

### Version 0.1.57 - 30 October 2026
- Automated release of [eeacms/reportek-cdr:5.14-10](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`fc1c3d875`](https://github.com/eea/helm-charts/commit/fc1c3d875de181aeb2205437241216b2dafcdc45)]

### Version 0.1.56 - 30 October 2026
- Automated release of [eeacms/reportek-cdr:5.14-9](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`43fab21ca`](https://github.com/eea/helm-charts/commit/43fab21ca726088e8b49ec338320de988d04ac5b)]

### Version 0.1.55 - 30 October 2026
- Automated release of [eeacms/reportek-cdr:5.14-8](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`54e93ec18`](https://github.com/eea/helm-charts/commit/54e93ec18176d683fa723b68698bee6572196b94)]

### Version 0.1.54 - 29 October 2026
- Automated release of [eeacms/reportek-cdr:5.14-7](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`e7533045d`](https://github.com/eea/helm-charts/commit/e7533045dbc931039749f1740c75ab3984dc3d7e)]

### Version 0.1.53 - 29 October 2026
- Automated release of [eeacms/reportek-cdr:5.14-6](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`069708be8`](https://github.com/eea/helm-charts/commit/069708be803624c97742eb00c21cb15034012aab)]

### Version 0.1.52 - 28 October 2026
- Automated release of [eeacms/reportek-cdr:5.14-5](https://github.com/eea/eea.docker.reportek.cdr-instance/releases) [EEA Jenkins - [`1b5544652`](https://github.com/eea/helm-charts/commit/1b554465267011034b708f6f26cbd01bab651705)]

### Version 0.1.51 - 28 October 2026
- Updated appVersion to 5.14-4 [Olimpiu Rob - [`c3c1777ad`](https://github.com/eea/helm-charts/commit/c3c1777ad566e85bc2ec013fe3e794957e31a9f6)]

### Version 0.1.50 - 01 October 2026
- Updated appVersion to z5-1.48 [Olimpiu Rob - [`e639e020`](https://github.com/eea/helm-charts/commit/e639e020b42eb635bdd13381f1b9be434ef77396)]

### Version 0.1.49 - 30 September 2026
- Updated appVersion to z5-1.47 [Olimpiu Rob - [`bfc3174e`](https://github.com/eea/helm-charts/commit/bfc3174e57a319fb93fad708a0781584ca855054)]

### Version 0.1.48 - 29 September 2026
- Updated appVersion to z5-1.46 [Olimpiu Rob - [`d95cbb4f`](https://github.com/eea/helm-charts/commit/d95cbb4f12467f5f989a00c8616d386f7227b387)]

### Version 0.1.47 - 28 September 2026
- Updated appVersion to z5-1.45 [Olimpiu Rob - [`356786d9`](https://github.com/eea/helm-charts/commit/356786d94643908275ff2807daf5db089d6deb0b)]

### Version 0.1.46 - 25 September 2026
- Updated appVersion to z5-1.44 [Olimpiu Rob - [`4d402052`](https://github.com/eea/helm-charts/commit/4d40205288c1dfd767ecb19fb5e4da6c0bb45f0f)]

### Version 0.1.45 - 24 September 2026
- Updated appVersion to z5-1.43 [Olimpiu Rob - [`55f2a0c9`](https://github.com/eea/helm-charts/commit/55f2a0c96432979b7e2ea278ec1c08fcfc6b33ce)]

### Version 0.1.44 - 24 September 2026
- Updated appVersion to z5-1.42 [Olimpiu Rob - [`b04e2cd0`](https://github.com/eea/helm-charts/commit/b04e2cd05132c453855b5e6d74c66754dd9acfe6)]

### Version 0.1.43 - 21 September 2026
- Updated appVersion to z5-1.41 [Olimpiu Rob - [`c0fbdc98`](https://github.com/eea/helm-charts/commit/c0fbdc986b02a52943d87d686208f0ec92f4a2e0)]

### Version 0.1.42 - 18 September 2026
- Updated appVersion to z5-1.40 [Olimpiu Rob - [`6ff8f87b`](https://github.com/eea/helm-charts/commit/6ff8f87b6784838755a5aac0e04b71a340dc4ff2)]

### Version 0.1.41 - 17 September 2026
- Updated appVersion to z5-1.39 [Olimpiu Rob - [`32eae07a`](https://github.com/eea/helm-charts/commit/32eae07a20f58e9556967977281845f51364de90)]

### Version 0.1.40 - 15 September 2026
- Updated appVersion to z5-1.38 [Olimpiu Rob - [`fde964a9`](https://github.com/eea/helm-charts/commit/fde964a9cc33e38d9bd095fee900068efc0f7c37)]

### Version 0.1.39 - 07 September 2026
- Updated appVersion to z5-1.37 [Olimpiu Rob - [`db86c194`](https://github.com/eea/helm-charts/commit/db86c1948ed6b95a8b5d93fe1b99f25e579d6433)]

### Version 0.1.38 - 04 September 2026
- Updated appVersion to z5-1.36 [Olimpiu Rob - [`29b93dd9`](https://github.com/eea/helm-charts/commit/29b93dd96471b5c987dee81ba06dc9707c6d1fda)]

### Version 0.1.37 - 27 August 2026
- Upgraded appVersion to z5-1.35 [Olimpiu Rob - [`ddcb4d8f`](https://github.com/eea/helm-charts/commit/ddcb4d8f85c7b1c28142e9d8db467b1a1ab27725)]

### Version 0.1.36 - 26 August 2026
- Updated appVersion to z5-1.34 [Olimpiu Rob - [`234aff58`](https://github.com/eea/helm-charts/commit/234aff58cb50091e2a866b3a4d6b2b1304a7c2af)]

### Version 0.1.35 - 26 August 2026
- Upgraded appVersion to z5-1.33 [Olimpiu Rob - [`1a5cc12a`](https://github.com/eea/helm-charts/commit/1a5cc12a2c6b9a18598cfc8d895927e546246e9e)]

### Version 0.1.34 - 12 August 2026
- Updated appVersion to z5-1.32 [Olimpiu Rob - [`60098004`](https://github.com/eea/helm-charts/commit/600980046f6fc689042df36ad975b5c725cca048)]

### Version 0.1.33 - 12 August 2026
- Updated appVersion to z5-1.31 [Olimpiu Rob - [`d42604c8`](https://github.com/eea/helm-charts/commit/d42604c868f4c98a64a97c0d34525c003d9035e3)]

### Version 0.1.32 - 28 July 2026
- Updated appVersion to z5-1.26 [Olimpiu Rob - [`a3799524`](https://github.com/eea/helm-charts/commit/a379952435963b0da36f8dc242932caae2dc4fd2)]

### Version 0.1.31 - 22 July 2026
- Renamed beakerSecret to sessionSecret, added session cookie opts [Olimpiu Rob - [`be765f99`](https://github.com/eea/helm-charts/commit/be765f993a7f14207c6c659701078e1d60caca68)]

### Version 0.1.30 - 16 July 2026
- Updated appVersion to z5-1.25 [Olimpiu Rob - [`e0621f0d`](https://github.com/eea/helm-charts/commit/e0621f0d4ade6d731e69dd0aeec16111776a9f7b)]

### Version 0.1.29 - 10 July 2026
- Added tolerations and affinity for webforms-proxy [Olimpiu Rob - [`0d6c8a5c`](https://github.com/eea/helm-charts/commit/0d6c8a5c89418a2c0a48b41afc3e43385c96e0af)]

### Version 0.1.28 - 08 July 2026
- Updated rn-varnish to 0.6.2 [Olimpiu Rob - [`82be4220`](https://github.com/eea/helm-charts/commit/82be42204846f6f0f66be85ad7642087278e69fb)]

### Version 0.1.27 - 06 July 2026
- Updated rn-varnish to 0.6.1 [Olimpiu Rob - [`e883c028`](https://github.com/eea/helm-charts/commit/e883c028dab1aa465c3397fe7165d6d9c835fd05)]

### Version 0.1.26 - 06 July 2026
- Release of dependent chart rn-varnish:0.6.0 [EEA Jenkins - [`d927293d`](https://github.com/eea/helm-charts/commit/d927293d402286823b59a4a4201e1993a5483299)]

### Version 0.1.25 - 04 July 2026
- Updated appVersion to z5-1.24 [Olimpiu Rob - [`e19049ff`](https://github.com/eea/helm-charts/commit/e19049ff2e6e3d4e6c3852ba27941f40d87fc8d4)]

### Version 0.1.24 - 01 July 2026
- Updated appVersion to z5-1.23 [Olimpiu Rob - [`4840372f`](https://github.com/eea/helm-charts/commit/4840372ffcbb1454bc12c4bd21351612b5cc0dbb)]

### Version 0.1.23 - 01 July 2026
- Updated appVersion to z5-1.22 [Olimpiu Rob - [`bf1e3b69`](https://github.com/eea/helm-charts/commit/bf1e3b69c1e7cf50f7c09428796b1fe17cfbc15e)]

### Version 0.1.22 - 26 June 2026
- Updated appVersion to z5-1.21 [Olimpiu Rob - [`9e39264a`](https://github.com/eea/helm-charts/commit/9e39264a4d7ff7439a019ecd81feaf7ad6c6f9c9)]

### Version 0.1.21 - 25 June 2026
- Bumped rn-local-converters to 0.1.13 [Olimpiu Rob - [`71311bb3`](https://github.com/eea/helm-charts/commit/71311bb313aee95191ac22bb95a5af493ce93fe6)]

### Version 0.1.20 - 25 June 2026
- Updated rn-local-converters to 0.1.12 [Olimpiu Rob - [`3bed6043`](https://github.com/eea/helm-charts/commit/3bed6043b95214aaf82ee33fce91b2d0c4db91a6)]

### Version 0.1.19 - 24 June 2026
- Bumped rn-local-converters to 0.1.11 [Olimpiu Rob - [`5c0c3e51`](https://github.com/eea/helm-charts/commit/5c0c3e519288b608406c0932fee05a62008fbf15)]

### Version 0.1.18 - 23 June 2026
- Updated rn-local-converters to 0.1.10 [Olimpiu Rob - [`904e77f8`](https://github.com/eea/helm-charts/commit/904e77f82a8bd80251d49d7c83cfee33fb07dafe)]

### Version 0.1.17 - 23 June 2026
- Updated rn-local-converters to 0.1.9 [Olimpiu Rob - [`2b27389e`](https://github.com/eea/helm-charts/commit/2b27389e7b0b17848b7d8ee36498755adfd70ef2)]

### Version 0.1.16 - 23 June 2026
- Updated rn-local-converters to 0.1.8 [Olimpiu Rob - [`96f83bf2`](https://github.com/eea/helm-charts/commit/96f83bf2144489932e087fd87019154cc19c7cf9)]

### Version 0.1.15 - 23 June 2026
- Updated rn-local-converters to 0.1.7 [Olimpiu Rob - [`45884344`](https://github.com/eea/helm-charts/commit/458843446f9398db1fdd308633d23d1f4bd5ba25)]

### Version 0.1.14 - 22 June 2026
- Updated appVersion to z5-1.19 [Olimpiu Rob - [`0e823bf0`](https://github.com/eea/helm-charts/commit/0e823bf0d7c959ff5b081a751ca66a74e091c6b2)]

### Version 0.1.13 - 20 June 2026
- Updated appVersion to z5-1.18 [Olimpiu Rob - [`974e7287`](https://github.com/eea/helm-charts/commit/974e72876896e37ba32eb8a7dd68ff4e60a4262f)]

### Version 0.1.12 - 15 June 2026
- Updated appVersion to z5-1.17 [Olimpiu Rob - [`9d7cb891`](https://github.com/eea/helm-charts/commit/9d7cb891cdcf13b31b35df759667c8efc7207280)]

### Version 0.1.11 - 12 June 2026
- Updated appVersion to z5-1.16 [Olimpiu Rob - [`0e13ba7a`](https://github.com/eea/helm-charts/commit/0e13ba7ae2f127ff19c26b7eee92f7cf27b8d9db)]

### Version 0.1.10 - 10 June 2026
- Updated appVersion to z5-1.15 [Olimpiu Rob - [`ef21d534`](https://github.com/eea/helm-charts/commit/ef21d5340c99708879ab1c202d0b8ecc057af173)]

### Version 0.1.9 - 10 June 2026
- Updated appVersion to z5-1.14 [Olimpiu Rob - [`d78fdb42`](https://github.com/eea/helm-charts/commit/d78fdb426a927f5ffd97646b0fc437e09e218431)]

### Version 0.1.8 - 04 June 2026
- Updated appVersion to z5-1.13 [Olimpiu Rob - [`a9a004de`](https://github.com/eea/helm-charts/commit/a9a004dea80ce94a71ec806d417adec2b165f88b)]

### Version 0.1.7 - 04 June 2026
- Updated appVersion to z5-1.12 [Olimpiu Rob - [`5a9c0d7f`](https://github.com/eea/helm-charts/commit/5a9c0d7fea7ab285b02786b119f1261530cf406d)]

### Version 0.1.6 - 03 June 2026
- Changed webforms proxy image tag to: 1.31.1-alpine [Olimpiu Rob - [`2c7ddad7`](https://github.com/eea/helm-charts/commit/2c7ddad7f05300c8b58538abb124fcafb9a4bac9)]

### Version 0.1.5 - 03 June 2026
- Updated appVersion to z5-1.11 [Olimpiu Rob - [`2cf6ed8d`](https://github.com/eea/helm-charts/commit/2cf6ed8dc137000ab9b69f596f0604c9d3209dc2)]

### Version 0.1.4 - 25 May 2026
- Updated appVersion to z5-1.10 [Olimpiu Rob - [`37517d1a`](https://github.com/eea/helm-charts/commit/37517d1ae4b7ccbc23171f65422b18b623767d26)]

### Version 0.1.3 - 21 May 2026
- Updated appVersion to z5-1.9 and added LDAP memcached deployment [Olimpiu Rob - [`d530fffb`](https://github.com/eea/helm-charts/commit/d530fffbad33b017485b067b05f38a4421191658)]

### Version 0.1.2 - 20 May 2026
- Set zeoserver image tag to z5-1.0 [Olimpiu Rob - [`7b728abb`](https://github.com/eea/helm-charts/commit/7b728abb1ea31d6e60de9bceaa9633920878ebcc)]

### Version 0.1.1 - 19 May 2026
- Fixed webforms proxy [Olimpiu Rob - [`de19303d`](https://github.com/eea/helm-charts/commit/de19303dce02ca717056182de12be9179741d6d4)]

### Version 0.1.0 - 18 May 2026
- Initial release.
