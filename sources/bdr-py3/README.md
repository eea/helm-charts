# Reportnet BDR on python 3

The Business Data Repository is part of the Reportnet architecture. The Business Data Repository is like a bookshelf, with data reports on the environment as submitted to international clients.

The chart runs the `eeacms/reportek-bdr` image (Zope 6 on Python 3), with a ZEO server, Valkey for sessions, memcached for LDAP lookups, ClamAV and the local converters, the BDR registries, PostgreSQL, LDAP and Apache (which also proxies the webforms).

## Network Security Policies

This Helm chart deploys Kubernetes Network Policies to enhance the security of the BDR application. Every workload has its own policy, on by default (see below), restricting both its ingress and its egress: network traffic is only allowed if explicitly permitted. Policies cannot use hostnames: outside services are allowed by IP range (`ipBlock`) and port.

**Key Network Policy Configurations:**

*   **Instance Pods (`instance.networkPolicy` in `values.yaml`):** on by default. Applies to the Zope instances only (the cron jobs have their own policies, below).
    *   Ingress: only on the Zope port, from the pods of the release whose `app.kubernetes.io/component` is listed in `instance.networkPolicy.allowedComponents` (default: `apache`, `bdr-registry`, `bdr-registry-notifications`, `european-cache-registry`); more rules in `instance.networkPolicy.additionalIngress`. The `helm test` pods (labelled `app.kubernetes.io/component: test`) are admitted by no policy: to run `helm test`, add `test` to `instance.networkPolicy.allowedComponents` and to the `networkPolicy.allowedComponents` of `zeoserver`, `local-converters`, `clamav` and `ldap` (and `apache.networkPolicy.ingressFrom`, as a podSelector).
    *   Egress: built-in rules cover DNS (any pod of `kube-system`, by namespace only), ZEO, the local converters, ClamAV, Valkey, memcached, the in-release LDAP, the registries and Postfix (25), plus RabbitMQ: any pod of the namespace `instance.networkPolicy.rabbitmq.namespace` (empty: the release namespace) on `instance.env.rabbitmqPort`, when `instance.env.rabbitmqEnabled`. Outside the cluster: the destinations `externalEgress.pods.zope` names (see "Egress outside the cluster" below), the ingress controllers' namespaces for sites served by this cluster (`instance.networkPolicy.egress.ingressControllers`), and `instance.networkPolicy.egress.ipBlockRules` (default: HTTPS outside the cluster, for EU Login, whose addresses are the European Commission's).
    *   `global.clusterCidrs` (shared with the subcharts, rn-apache included; default `10.42.0.0/16`, `10.43.0.0/16`, `169.254.0.0/16`: RKE2's pod and service networks and link-local addresses) is added to the `except` list of every `ipBlock` in `ipBlockRules` and `rawRules` whose range contains it, so `0.0.0.0/0` means "outside the cluster". The sync jobs' extra egress uses it too.

    A list set in an environment's values replaces the chart's default list instead of adding to it, so repeat any default rule you still need. You can configure egress rules in two ways:

    1. Using `ipBlockRules`: Define IP-based rules with specific ports for each CIDR block:
    ```yaml
    instance:
      networkPolicy:
        egress:
          ipBlockRules:
            - cidr: 192.0.2.0/24  # Another network
              ports:
                - protocol: TCP
                  port: 443     # HTTPS
                - protocol: TCP
                  port: 80      # HTTP
            - cidr: 198.51.100.0/24  # Another network
              ports:
                - protocol: TCP
                  port: 5432    # PostgreSQL
    ```

    2. Using `rawRules`: For more complex scenarios, define individual egress rules using the full power of Kubernetes NetworkPolicy `to` specifications:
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

    You can use `rawRules` to define:
    *   **IP Block Rules:** Target egress traffic to specific IP address ranges
    *   **Namespace Selector Rules:** Target pods in other namespaces based on namespace labels and pod labels
    *   **Pod Selector Rules:** Target pods within the same namespace based on pod labels
    *   **Service Account Selector Rules (Advanced):** Target pods based on their service accounts



*   **Cron jobs (`cron.networkPolicy`):** on by default; one policy per kind of job, rendered with the jobs, none accepting connections. zeopack (component `cron-zeopack`): out to DNS and ZEO only. Sync jobs (`cron-sync`): out to DNS and `cron.networkPolicy.syncTargets` (default: `european-cache-registry` on 5000, `bdr-registry-notifications` on 12301, the services their `syncURL`s point at), plus `cron.networkPolicy.syncAdditionalEgress`. No cron job runs Zope code, so `cron` is not among the components this chart admits to ZEO, the converters and ClamAV.


*   **Valkey and memcached (`valkey.networkPolicy`, `memcached.networkPolicy`):** on by default. Neither has authentication, so only the Zope instances of the release may connect (plus the registry notifications for Valkey); no egress. Add other sources with `extraFrom` (a list of NetworkPolicy peers).

*   **Apache (`apache.networkPolicy`):** on by default. Port 80 is admitted from `apache.networkPolicy.ingressFrom`, set here to the `kube-system` and `traefik-system` namespaces (the subchart's default admits no one), and lets Apache out to DNS, Zope and the registries; outside the cluster only to `externalEgress.pods.apache` (the webforms), with `apache.networkPolicy.httpsEgress: false`. A proxied mailtrap (`apache.mailtrap`, `service: <release>-postfix-mailtrap`) needs a rule to the Postfix pods on 80.

*   **ZEO, local converters, ClamAV:** the subcharts' policies admit the `networkPolicy.allowedComponents` this chart sets for them (ZEO: `zope`, `cron-zeopack`; the local converters and ClamAV: `zope`). The subcharts' own default admits no one. `clamav.networkPolicy.nodeCidr` stays empty: 10.0.0.0/8 would admit every pod in the cluster.

*   **LDAP and PostgreSQL:** the `ldap` subchart's policy is on (`ldap.networkPolicy.enabled`) and admits its `networkPolicy.allowedComponents` (`zope`, `bdr-registry`, `bdr-registry-notifications`) on 389/636; out: DNS, and 636 to the upstream LDAP only (`externalEgress.pods.ldap`, with `ldap.networkPolicy.ldapsEgress: false`). PostgreSQL admits only the registry pods on 5432 (`postgresql.primary.networkPolicy`), and its egress is limited to DNS (`allowExternalEgress: false`).

*   **Postfix:** the bundled chart's policy admits every pod of the namespace on 25 (in `dryrun` with `mailtrap.httpenabled`, also port 80 from any source); the chart has no setting to narrow it. Outside `dryrun` it restricts egress to the relay port and DNS when `mtpPort` is set; in `dryrun`, `templates/postfix-netsecpol.yaml` restricts egress to DNS. The mailtrap UI is the `<fullname>-mailtrap` service (port 80).

**Modifying Network Policies:**

To customize the network policies, modify the `instance.networkPolicy.egress` section and the subcharts' `networkPolicy` values in your `values.yaml` file. Refer to the Kubernetes Network Policy documentation for details on how to define rules using `ipBlock`, `namespaceSelector`, `podSelector`, ports, and protocols.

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
  `zeoserver.zeoGid: 1000` (the instance pods run as 1000:1000, see
  `securityContext`). The ZEO server and instance pods share the same
  filesystem, so their UIDs must match. rn-zeoserver 0.3.1 and later run ZEO
  as 1000:1000 by default.

When `zeoSharedBlobDir: on`, the instance Deployment mounts the StatefulSet's
PVC by computed name: `<zeoserver.storageName>-<Release.Name>-zeoserver-0`.

### Enabling on a fresh deployment

If you're deploying for the first time:

1. Set the values above before the first `helm install`.
2. Make sure your storage class supports `ReadWriteMany` (the chart only
   declares the access mode; the cluster must back it).


## Pod security

- `podSecurityContext` / `securityContext` apply to the Zope instances and the
  cron jobs: RuntimeDefault seccomp, non-root 1000:1000 (the image user
  `zope-www`), no privilege escalation, all capabilities dropped. No fsGroup
  (the kubelet would change the group of every file on the volumes): the blob
  cache emptyDir is mounted as is, writable by every user, so there is no root
  init container. Read-only root filesystem: the cron containers write only
  `/tmp` (an emptyDir); for Zope, the entrypoint's generated configuration and
  Zope's clienthome go to emptyDirs on `/opt/zope/etc` (the image's files
  copied in first by the `zope-etc` init container, as the Zope user) and
  `/opt/zope/var`. Measured with the 6.3-16 images, read-only, in the paths tested (startup,
  ZEO with shared and cached blobs, the zip cache, Beaker sessions in Valkey,
  ZMI uploads, `zconsole run`): nothing else is written outside these, `/tmp`
  and the data volumes. An image that does not compile
  its translations at build only logs a warning per missing `.mo` file. The
  entrypoint's `inituser` (with `ZOPE_ADMIN_PASSWORD`, which the chart does not
  set) needs a base image that skips it on a read-only filesystem.
- Valkey runs as 999:1000 and memcached as 11211, with the same restrictions
  (`valkey.securityContext`, `memcached.securityContext`). With
  `valkey.persistence.enabled` the Valkey Deployment uses the `Recreate`
  strategy, so the old pod releases its ReadWriteOnce volume before the new
  one starts; sessions are kept, but Valkey is unreachable while it restarts.
  Without persistence a restart drops all sessions (users log in again).
- Postfix (bundled chart) starts as root: it gets RuntimeDefault seccomp and
  no privilege escalation (`postfix.podSecurityContext` /
  `postfix.securityContext`), and keeps its capabilities. Its chart (3.3.1+)
  mounts no service account token.
- None of the other in-scope pods mount a service account token. The registry
  charts (out of scope) still do: the notifications Deployments through their
  own ServiceAccounts, the European registry through `default`.

## Sessions

The Zope sessions are in Valkey (Beaker, `instance.env.useBeakerSession`), keyed
by `SESSION_SECRET`. There is no sessions volume any more: the
`<release>-sessions-storage` PVC, its cleanup cron job and `BEAKER_PATH` /
`BEAKER_SECRET` were left from the file-based sessions and nothing read them.
The PVC has `helm.sh/resource-policy: keep`, so an upgrade leaves it behind:
delete it by hand once the upgrade is done
(`kubectl -n <namespace> delete pvc <release>-sessions-storage`).

## LDAP cache (memcached)

The Zope instances use memcached as a backend cache for LDAP lookups via the
`LDAP_MEMCACHED_SERVERS` env var (comma-separated `host:port`). To deploy an
in-cluster memcached and wire it up:

```yaml
memcached:
  enabled: true                          # deploys memcached + Service on TCP/11211

instance:
  env:
    ldapMemcachedServers: "bdr-py3-memcached:11211"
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

The chart has no addresses: it is public. Each deployment sets the `cidrs` of
its destinations (and any internal hosts) in its own values, kept with the
deployment's other values (e.g. a `values-egress.yaml` passed with `-f`). They
are needed only restricted, where the render fails while a destination a pod
lists has none, and by `scripts/check-egress.py`.

Each pod entry has `ownPolicy`, the values path of the switch of the pod's own
NetworkPolicy (e.g. `instance.networkPolicy.enabled`): while that is off, its
`-outside` policy is not rendered, since it would then be the pod's only egress
policy and cut it off from DNS and the cluster. Its `podSelector` must select
the same pods as the pod's own policy, never pods that have none (such as the
`helm test` pods).

| Destination | Ports | Hosts | Used by |
|---|---|---|---|
| `eea-front-main` | 443 | rod, bdr | Zope: ROD (obligations, countries), `webq_url`, "sync collection" |
| `eea-front-services` | 443 | webq2test, bdr-test | Apache on bdr-test and bdr-dev: the test webforms; Zope on bdr-test: its own hostname |
| `eea-uns-http` | 80 | uns | Zope: UNS notifications (http) |
| `eea-front-bdr` | 443 | convertersbdr, webformsbdr | Zope: QA, remote conversions; Apache: the webforms |
| `webforms-http` | 80 | an internal host, set by the deployment | Apache: the webforms (http) |
| `eionet-ldap` | 636 | ldap2 | LDAP: the replication (`ldap.syncURL`) |

Several EEA sites share one front proxy address, so
allowing it reaches every site behind it: restricted is narrower than
"anywhere", not exact.

The pods with a list: `zope`, `apache` and `ldap`. Apache and LDAP only lose
their own "anywhere" rule with `apache.networkPolicy.httpsEgress: false` and
`ldap.networkPolicy.ldapsEgress: false` (set here), which need the rn-apache
and rn-bdr-ldap releases that have these options: older ones ignore them and
keep HTTPS / LDAPS to anywhere. That matters only restricted: open, their
`-outside` policies allow the same ports to anywhere.

Not in it, on purpose: Sentry (served by this cluster's own ingress, see the
next section), the in-cluster services, EU Login
(`ecas.ec.europa.eu`, `webgate.ec.europa.eu`: the European Commission's
addresses; Zope keeps HTTPS to anywhere in `instance.networkPolicy.egress.ipBlockRules`
until there is an egress proxy), ClamAV's signature updates (Cloudflare: the
clamav subchart keeps HTTPS to anywhere), Postfix's relay (the postfix chart
allows port 25 to anywhere itself) and the registries (out of scope: their
charts allow HTTPS to anywhere).

The list was derived from configuration on 2026-12-11, not measured: the values
files of every deployment, the CDR and BDR Data.fs (Applications,
ReportekEngine, acl_users, Converters) and the outbound calls in
Products.Reportek.
Restricted, if a host moves, its connections hang until they time out: check
with `scripts/check-egress.py` (below) and update `cidrs`. A deployment overrides a
destination's `cidrs`, or a pod's `destinations` list, in its own values file
(maps merge, lists replace): the test webforms and the dev clusters' own
hostnames are set that way.

#### Keeping the list current

The `hosts` of each destination are the source of truth; `cidrs` is what they
resolved to. Two things make it go stale:

- **An EEA service moves to another address.** Restricted, its connections
  hang until they time out. Before turning `restricted` on, before every upgrade
  of a restricted deployment, and whenever something hangs, run (read-only):

  ```sh
  scripts/check-egress.py -r <release> -n <namespace> \
      -f values-egress.yaml -f values-<env>.yaml -f values-<env>-secrets.yaml
  ```

  It renders this deployment's `-outside` policies with the same values files
  you deploy with, resolves every host inside a running Zope pod (`kubectl exec
  ... getent`, the cluster's DNS), and reports `MOVED` (a host resolves outside
  its destination's cidrs), `UNUSED` (a cidr no host resolves to), `NO DNS`,
  and `NO CIDRS` / `NO HOSTS` (the values file with the addresses missing?).
  Exit 0: all match; 1: update `externalEgress.destinations`; 2: the check
  failed. `--pod` picks the pod, `--local` resolves on your machine instead
  (EEA network only; internal names may resolve only in the cluster). `scripts/` is
  not packaged with the chart.
- **Zope gets a new outside dependency**: a new QA, FME or REST application in
  the ZMI, a new ReportekEngine URL, a new environment variable with a URL.
  Whoever adds it adds its host to a destination (a new one if its address is
  not listed yet: `getent hosts <host>`, its address in the deployment's values), lists the destination on the pod in
  `externalEgress.pods`, and runs the check.

### Calling a site served by this cluster (`instance.networkPolicy.egress.ingressControllers`)

Zope may call public hostnames that this cluster's own ingress serves: Sentry
(`sentry.eea.europa.eu`), the site itself, and on the production cluster the
EEA sites behind the front address that is its own load balancer (converters,
CR, webq2test; measured on cdrtest, 2026-12-14). Such a connection is forwarded
to an ingress-controller pod before the NetworkPolicy is checked, so neither an
ipBlock for that address (restricted) nor `0.0.0.0/0` with the
`global.clusterCidrs` exclusion (relaxed) lets it through: it times out. This
rule allows the controllers' namespaces instead, each entry on its own `ports`
(default 80, 443). Because the policy sees the connection after the DNAT, these
are the controllers' **container** ports: `kube-system` (RKE2 ingress-nginx) 80,
443; `traefik-system` (Traefik) 8000, 8443, its `web` and `websecure`
entrypoints, not 80/443. Set it to `[]` to disallow.

Other pods that call such sites get the same rules with
`externalEgress.pods.<pod>.ingressControllers: true`: on by default for Apache (it proxies the webforms, webq2test on the production cluster).

### Valkey password (`valkey.auth`)

Off by default. With `valkey.auth.enabled: true`, Valkey requires a password
(`--requirepass`) and Zope gets it as `REDIS_PASSWORD` from the Secret;
Products.Reportek adds it to `REDIS_URL`, which stays without it (and logs the
URL with the password masked). Without `REDIS_PASSWORD`, Zope connects as
before. The password comes from `valkey.auth.password` in the secrets values
file (no whitespace; e.g. `openssl rand -hex 32`) or from
`valkey.auth.existingSecret` (key `valkey.auth.existingSecretKey`, default
`password`). Turn it on only with a Products.Reportek release that reads
`REDIS_PASSWORD`: an older one would connect without the password and lose its
sessions. On BDR it also cuts the registry notifications app off
Valkey: it reads only `REDIS_HOST`/`REDIS_PORT` and has no password setting.

## Values files and secrets

Each environment is deployed with two values files, on top of this chart's
`values.yaml` (which Helm loads by itself):

- `values-<env>.yaml`: the environment's settings (hostnames, resources,
  RabbitMQ namespace, the `synccronjobs` list, ...). No credentials.
- `values-<env>-secrets.yaml`: the credentials only, kept out of version control
  and readable only by its owner (`chmod 600`).

Both are required, the secrets file last so that its values win:

```sh
helm upgrade --install <release> ./bdr-py3 -n <namespace> \
  -f values-<env>.yaml -f values-<env>-secrets.yaml
```

The secrets file holds the values below (each can instead come from an existing
Secret, see "Secret handling"):

```yaml
instance:
  env:
    sessionSecret: "..."        # required unless instance.existingSecret
    rabbitmqPass: "..."
    sentryDSN: "..."
postgresql:
  auth:
    postgresPassword: "..."     # or postgresql.auth.existingSecret
    password: "..."
postfix:
  mtpPass: "..."                # relay password (not in dryrun); or postfix.mtpPassExistingSecret
  mailtrap:
    mtPasswd: "..."             # mailtrap UI password (dryrun environments)
ldap:
  rootPW: "..."
  bdrrootPW: "..."
  syncPW: "..."
apache:
  adminAuth:
    htpasswd: "..."             # or apache.adminAuth.existingSecret
registries:                     # with createSecret: true (the default)
  bdrRegistry:
    secrets: {secretKey: "...", authLdapBindPassword: "...", bdrApiAuthPassword: "...", databasesPassword: "...", ldapEditPassword: "...", sentryDsn: "..."}
  notifications:
    secrets: {secretKey: "...", bdrApiPassword: "...", bdrRegistryToken: "...", databasesPassword: "...", ecrRegistryToken: "...", notificationsToken: "...", sentryDsn: "..."}
  europeanRegistry:
    secrets: {apiPassword: "...", apiToken: "...", bdrApiKey: "...", bdrEndpointPassword: "...", dbPass: "...", sentryDsn: "...", stocksApiToken: "..."}
cron:
  syncTokens:                   # by tokenSecretKey, or cron.tokenSecretName
    sync-fgases: "..."
```

Deployed without the secrets file, rendering fails on the required values
(`instance.env.sessionSecret`, the registries' `secretKey`, and `htpasswd` or a
token when admin paths or sync jobs are enabled); the other credentials would
silently be empty. Always pass the secrets file.

Keep only maps in the secrets file. Helm merges maps across values files but
replaces lists: that is why the sync jobs' tokens go in the `cron.syncTokens`
map, while the `synccronjobs` list stays in `values-<env>.yaml` without tokens.

## Secret handling

The instance supports either:

- `instance.existingSecret`, containing `SESSION_SECRET`,
  `RABBITMQ_PASS`, and `SENTRY_DSN`; or
- an inline `instance.env.sessionSecret` injected at deployment time.

No credential placeholders are shipped. Inline Secret changes alter the pod
checksum and roll the instance Deployment. For an external Secret, changing the
Secret name rolls the Deployment; changing only its contents requires a
reloader controller or an explicit rollout.

The BDR registry and the registry notifications are Django apps whose images
fall back to a `SECRET_KEY` published in the image. With `createSecret: true`,
`registries.bdrRegistry.secrets.secretKey` and
`registries.notifications.secrets.secretKey` are required (rendering fails
without them, or with the image defaults); use long random values, distinct per
environment and per app. With `createSecret: false`, the external Secret must
provide `SECRET_KEY`. Changing a key logs users out of that app. The apps read
it at start, so a changed key takes effect when their pods restart.

PostgreSQL supports `postgresql.auth.existingSecret` with the configured
`postgres-password`, `password`, and `replication-password` keys. Admin ingress
auth similarly accepts `apache.adminAuth.existingSecret` with `auth` (nginx)
and `users` (Traefik) keys, or a deploy-time `htpasswd` value.

## Sync CronJob credentials and deadlines

When `cron.tokenSecretName` is empty, the chart renders
`templates/cron-sync-secret.yaml` as the `bdr-py3-sync-tokens` Secret in the
release namespace. Each enabled job contributes its `token` under the key set
by `tokenSecretKey`. The token can also be given in `cron.syncTokens`, keyed by
`tokenSecretKey`: a map, so the tokens can be kept in a separate secrets values
file while the `synccronjobs` list (which Helm does not merge across files)
stays in the environment's values file:

```yaml
cron:
  tokenSecretName: ""

synccronjobs:
  - name: sync-fgases
    enabled: true
    schedule: "2-59/5 * * * *"
    tokenSecretKey: sync-fgases
    token: "" # or cron.syncTokens.sync-fgases; never commit a production token
    syncURL: https://example.invalid/sync
    backoffLimit: 1
    resources:
      requests:
        memory: 16Mi
      limits:
        memory: 16Mi
```

Alternatively, set `cron.tokenSecretName` to a caller-managed Secret containing
those keys; the chart will not render its own sync token Secret. Inline token
values are stored both in the Kubernetes Secret and in Helm release state, like
other chart-managed Secret values.

Curl runs directly without a shell and has connect/request timeouts. Job and
schedule deadlines prevent a hung job from blocking future executions under
`concurrencyPolicy: Forbid`.

## Releases

### Version 1.1.9 - 17 December 2026
- Updated appVersion to 6.4-2 [Olimpiu Rob - [`3fdc74d4f`](https://github.com/eea/helm-charts/commit/3fdc74d4f2354cadc61e4a7830c7fbb116cacd6a)]

### Version 1.1.8 - 15 December 2026
- Updated appVersion to 6.4-1 [Olimpiu Rob - [`7f5ee57ae`](https://github.com/eea/helm-charts/commit/7f5ee57aecd9d3e9065f4c82021cac3f9858fc1a)]

### Version 1.1.7 - 15 December 2026
- Updated appVersion to 6.3-18 [Olimpiu Rob - [`a63b1f5b7`](https://github.com/eea/helm-charts/commit/a63b1f5b71083b32a7fbc0ed5603ffae1023a417)]

### Version 1.1.6 - 14 December 2026
- Updated appVersion to 6.3-17 [Olimpiu Rob - [`b63b8992a`](https://github.com/eea/helm-charts/commit/b63b8992a98c4929ca217650df4eb2f2b711e379)]

### Version 1.1.5 - 14 December 2026
- Read-only root filesystem for Zope: emptyDirs on /opt/zope/etc (filled by a zope-etc init container) and /opt/zope/var; remove the sessions volume, its cleanup cron job, BEAKER_PATH and BEAKER_SECRET [Olimpiu Rob - [`a27ee960b`](https://github.com/eea/helm-charts/commit/a27ee960b45ecc33bebff9d58df4f5067dce1c4c)]

### Version 1.1.4 - 14 December 2026
- Egress to the ingress controllers on their container ports (Traefik 8000/8443, per-entry ports), also for the webforms proxy / Apache (externalEgress.pods.<pod>.ingressControllers): sites behind this cluster's own load balancer timed out. scripts/check-egress.py resolves with Zope's own Python in the pod (sh + getent as fallback) [Olimpiu Rob - [`39ea421b5`](https://github.com/eea/helm-charts/commit/39ea421b54fcbb194c037335945562ef9957367f)]

### Version 1.1.3 - 14 December 2026
- Fixed comment [Olimpiu Rob - [`b512f5cc9`](https://github.com/eea/helm-charts/commit/b512f5cc91882d0ae2f4b1c8969eb19743e892b9)]

### Version 1.1.2 - 14 December 2026
- Updated appVersion to 6.3-16 [Olimpiu Rob - [`21f3ccedc`](https://github.com/eea/helm-charts/commit/21f3ccedc184a778829b5556b8a7de98ba6920ad)]

### Version 1.1.1 - 14 December 2026
- Hardening: Valkey password (valkey.auth; Zope gets REDIS_PASSWORD), Zope to sites behind this cluster's ingress (instance.networkPolicy.egress.ingressControllers), outside egress by destination for Zope, Apache and LDAP (externalEgress; restricted false by default: anywhere on the destinations' ports; no addresses in the chart: deployments set the cidrs; apache httpsEgress and ldap ldapsEgress off), webforms proxy removed (Apache proxies the webforms), scripts/check-egress.py (not packaged), measured/verified notes, X-XSS-Protection 0, Permissions-Policy instead of Feature-Policy, Cache-Control no-store on the admin routes, subcharts rn-zeoserver 0.3.3, rn-local-converters 0.1.17, rn-clamav 1.0.3, rn-bdr-ldap 0.1.7, postfix 3.3.2, rn-apache 0.4.0 [Olimpiu Rob - [`be2b2aaa7`](https://github.com/eea/helm-charts/commit/be2b2aaa7aebf0c32469ef199afbda05ff26af0f)]

### Version 1.0.0 - 10 December 2026
- Security hardening: CSP added not set, REPORTEK_SITE_URL, clamavFailMode closed, required registry SECRET_KEYs, non-root pods without SA tokens, instance egress and tighter network policies, webforms TLS verify; bumped rn-zeoserver 0.3.1, rn-clamav 1.0.1, rn-local-converters 0.1.15, rn-bdr-ldap 0.1.4, rn-bdr-registry 0.2.2, rn-bdr-registry-notifications 0.2.3, rn-apache 0.3.2 [Olimpiu Rob - [`629cc4047`](https://github.com/eea/helm-charts/commit/629cc4047da6af6eda1f55adeee2574174e6ff09)]

### Version 0.2.21 - 27 November 2026
- Added clamavFailMode env variable [Olimpiu Rob - [`fa8319ccc`](https://github.com/eea/helm-charts/commit/fa8319ccc60c49e579f471cc4016cf2bd5b29f42)]

### Version 0.2.20 - 27 November 2026
- Added zip upload related env variables [Olimpiu Rob - [`664cb62c0`](https://github.com/eea/helm-charts/commit/664cb62c0319174d7e68a624aeca8620b0dda857)]

### Version 0.2.19 - 26 November 2026
- Automated release of nginx:1.31.10 [Valentina Balan - [`05e9ed39b`](https://github.com/eea/helm-charts/commit/05e9ed39b5c14bdd94a77ff1f5c893930550c86f)]

### Version 0.2.18 - 19 November 2026
- Bumped webforms proxy image to nginx:1.31.9-alpine [Olimpiu Rob - [`63ab7115f`](https://github.com/eea/helm-charts/commit/63ab7115f493befb2107438f481045ecdad20a63)]

### Version 0.2.17 - 18 November 2026
- Automated release of [eeacms/reportek-bdr:6.3-14](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`4a7f07d82`](https://github.com/eea/helm-charts/commit/4a7f07d829721ba0dd92e13505e8e58f2dfd3400)]

### Version 0.2.16 - 17 November 2026
- Automated release of [eeacms/reportek-bdr:6.3-13](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`f3650c5ee`](https://github.com/eea/helm-charts/commit/f3650c5ee6dae66374744f261f879ef0a8e5a3ab)]

### Version 0.2.15 - 17 November 2026
- Automated release of [eeacms/reportek-bdr:6.3-12](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`be1af1e62`](https://github.com/eea/helm-charts/commit/be1af1e623b97d6cb7069859e3e054c34545f094)]

### Version 0.2.14 - 16 November 2026
- Automated release of [eeacms/reportek-bdr:6.3-11](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`70dc0ee88`](https://github.com/eea/helm-charts/commit/70dc0ee8816e7a79c5c07019de561df19e63ccee)]

### Version 0.2.13 - 16 November 2026
- Added registrySharedCache [Olimpiu Rob - [`b793b9049`](https://github.com/eea/helm-charts/commit/b793b9049a668ddf50722ef32c445b8fec4ba3d9)]

### Version 0.2.12 - 13 November 2026
- Automated release of [eeacms/reportek-bdr:6.3-9](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`a918be02a`](https://github.com/eea/helm-charts/commit/a918be02ae5399f620d3bb590ed5d4b178871d0f)]

### Version 0.2.11 - 13 November 2026
- Automated release of [eeacms/reportek-bdr:6.3-8](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`83159b518`](https://github.com/eea/helm-charts/commit/83159b518a1b751fc2b8d5551527cea97ae159f6)]

### Version 0.2.10 - 13 November 2026
- Automated release of [eeacms/reportek-bdr:6.3-7](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`ad5d6a02f`](https://github.com/eea/helm-charts/commit/ad5d6a02f99b01bcc52f0c57188cd646550bea68)]

### Version 0.2.9 - 12 November 2026
- Updated rn-bdr-european-registry to 1.0.6 [Diana Boiangiu - [`0a49bc227`](https://github.com/eea/helm-charts/commit/0a49bc227d2dce7ef0a36929b34773d8eb5dad7c)]

### Version 0.2.8 - 11 November 2026
- Automated release of [eeacms/reportek-bdr:6.3-6](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`4c602216f`](https://github.com/eea/helm-charts/commit/4c602216fe27cd51c7ebcc204ffdc1b732a60604)]

### Version 0.2.7 - 11 November 2026
- Added zodbCacheSize, zodbCacheSizeBytes and zopeSecurityPolicy envs [Olimpiu Rob - [`3f0894c67`](https://github.com/eea/helm-charts/commit/3f0894c675466371144f579cb7f0b1cdbb1dca05)]

### Version 0.2.6 - 11 November 2026
- Automated release of [eeacms/reportek-bdr:6.3-5](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`7de17c697`](https://github.com/eea/helm-charts/commit/7de17c69751da4c77f6532df00e05b77639eed96)]

### Version 0.2.5 - 06 November 2026
- Automated release of [eeacms/reportek-bdr:6.3-4](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`02938bfc6`](https://github.com/eea/helm-charts/commit/02938bfc61682249b02d2eb7d4ad998cf6b5a00d)]

### Version 0.2.4 - 04 November 2026
- Automated release of [eeacms/reportek-bdr:6.3-3](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`0272ce631`](https://github.com/eea/helm-charts/commit/0272ce631d6355bc1e1984c45bcc5a384bf2f873)]

### Version 0.2.3 - 04 November 2026
- Automated release of [eeacms/reportek-bdr:6.3-2](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`e0433fc37`](https://github.com/eea/helm-charts/commit/e0433fc37b364ca82505405617f4c134ea32f832)]

### Version 0.2.2 - 03 November 2026
- Fallback to default zeoserver image tag in cronzeopack if not overriden [Olimpiu Rob - [`30c24fa9e`](https://github.com/eea/helm-charts/commit/30c24fa9e9d5c74f4131c8a145f13edf0fa0d4c2)]

### Version 0.2.1 - 03 November 2026
- Removed tag from cronzeopack in values [Olimpiu Rob - [`e42c94811`](https://github.com/eea/helm-charts/commit/e42c9481111ee86dedb65316c2b8ca94b1e15c81)]

### Version 0.2.0 - 03 November 2026
- Updated rn-zeoserver to 0.3.0 [Olimpiu Rob - [`0110266bf`](https://github.com/eea/helm-charts/commit/0110266bfd042bbc1a9f0aba07755b6597f95b60)]

### Version 0.1.31 - 03 November 2026
- Automated release of [eeacms/reportek-bdr:6.3-1](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`3279d50e2`](https://github.com/eea/helm-charts/commit/3279d50e2db48c5b055b727261cfa8c24ee13154)]

### Version 0.1.30 - 02 November 2026
- Automated release of [eeacms/reportek-bdr:5.14-11](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`a9bdc2e25`](https://github.com/eea/helm-charts/commit/a9bdc2e2520c7bfa1434d06d506315e8f201407c)]

### Version 0.1.29 - 30 October 2026
- Automated release of [eeacms/reportek-bdr:5.14-10](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`7aa886f81`](https://github.com/eea/helm-charts/commit/7aa886f81a88659eb7ddad515b57395b1c802c4c)]

### Version 0.1.28 - 30 October 2026
- Automated release of [eeacms/reportek-bdr:5.14-9](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`cb8b6d931`](https://github.com/eea/helm-charts/commit/cb8b6d931e87664f4954058525b609bdec6c3b88)]

### Version 0.1.27 - 30 October 2026
- Automated release of [eeacms/reportek-bdr:5.14-8](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`5de242bbd`](https://github.com/eea/helm-charts/commit/5de242bbd59e13f3d07a033d3d652a659136d382)]

### Version 0.1.26 - 29 October 2026
- Automated release of [eeacms/reportek-bdr:5.14-7](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`b04a0dca3`](https://github.com/eea/helm-charts/commit/b04a0dca32cdcea3b2dcd4af9d44dde44ba90928)]

### Version 0.1.25 - 29 October 2026
- Automated release of [eeacms/reportek-bdr:5.14-6](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`08b823122`](https://github.com/eea/helm-charts/commit/08b823122a3e6a9d2303a553b1c5fad282cb5d90)]

### Version 0.1.24 - 28 October 2026
- Automated release of [eeacms/reportek-bdr:5.14-5](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`792dcdd08`](https://github.com/eea/helm-charts/commit/792dcdd0811f2f622bc24c7a0dbfcd0971f83a5f)]

### Version 0.1.23 - 28 October 2026
- Updated appVersion to 5.14-4 [Olimpiu Rob - [`05da0f45b`](https://github.com/eea/helm-charts/commit/05da0f45b1505d14a9167205870a13cabcd77e91)]

### Version 0.1.22 - 27 October 2026
- Release of dependent chart rn-apache:0.3.0 [EEA Jenkins - [`aab3bc452`](https://github.com/eea/helm-charts/commit/aab3bc452d3953e450fcb602317da3480e162292)]

### Version 0.1.21 - 01 October 2026
- Updated appVersion to z5-1.23 [Olimpiu Rob - [`c208f28d`](https://github.com/eea/helm-charts/commit/c208f28de255473167d992f7126ba23c91323bd4)]

### Version 0.1.20 - 30 September 2026
- Updated appVersion to z5-1.22 [Olimpiu Rob - [`2f71211a`](https://github.com/eea/helm-charts/commit/2f71211a9a47c37e755bfabed27a1eea74626d38)]

### Version 0.1.19 - 29 September 2026
- Updated appVersion to z5-1.21 [Olimpiu Rob - [`3eb376a9`](https://github.com/eea/helm-charts/commit/3eb376a93dc043ac6785be9f3b289209cf64a613)]

### Version 0.1.18 - 28 September 2026
- Updated appVersion to z5-1.20 [Olimpiu Rob - [`db7ec894`](https://github.com/eea/helm-charts/commit/db7ec894f6fe67009e7c6a4f5f309483bf9819c5)]

### Version 0.1.17 - 25 September 2026
- Updated appVersion to z5-1.19 [Olimpiu Rob - [`85189eb1`](https://github.com/eea/helm-charts/commit/85189eb1ab4fb746ae5257ffca40657c2312ac04)]

### Version 0.1.16 - 24 September 2026
- Updated appVersion to z5-1.18 [Olimpiu Rob - [`c7ef1dfe`](https://github.com/eea/helm-charts/commit/c7ef1dfe39433e77185e09557e1cc1c3931b48ec)]

### Version 0.1.15 - 24 September 2026
- Updated appVersion to z5-1.17 [Olimpiu Rob - [`65427554`](https://github.com/eea/helm-charts/commit/654275544ccfa7fac158f5d8e50c11647328791c)]

### Version 0.1.14 - 21 September 2026
- Updated appVersion to z5-1.16 [Olimpiu Rob - [`3b2724d7`](https://github.com/eea/helm-charts/commit/3b2724d7685518ec83d0fb84743eaf93709a5464)]

### Version 0.1.13 - 18 September 2026
- Updated appVersion to z5-1.15 [Olimpiu Rob - [`14758c2a`](https://github.com/eea/helm-charts/commit/14758c2aa0be43c1784a25fba238df86616475d9)]

### Version 0.1.12 - 17 September 2026
- Updated appVersion to z5-1.14 [Olimpiu Rob - [`6f116498`](https://github.com/eea/helm-charts/commit/6f1164981c3bc9e0587bfe32b767471b6bfbfe4f)]

### Version 0.1.11 - 15 September 2026
- Updated appVersion to z5-1.13 [Olimpiu Rob - [`a05bec36`](https://github.com/eea/helm-charts/commit/a05bec36e67cc69004660d3d6eac96ef7b45245e)]

### Version 0.1.10 - 10 September 2026
- Updated sync-cronjobs shared settings, updated questions [Olimpiu Rob - [`eec3071c`](https://github.com/eea/helm-charts/commit/eec3071ce3713252493538154cc929bc186a36d3)]

### Version 0.1.9 - 09 September 2026
- Updated registries versions and added configmaps and secrets for their envs [Olimpiu Rob - [`b9aaa0a6`](https://github.com/eea/helm-charts/commit/b9aaa0a6a9d7616cd1e2137cb1d4f9817bd33b8a)]

### Version 0.1.8 - 07 September 2026
- Updated appVersion to z5-1.12 [Olimpiu Rob - [`ff9d1126`](https://github.com/eea/helm-charts/commit/ff9d112639d459b6cb8c447994aa8717d62153d6)]

### Version 0.1.7 - 04 September 2026
- Updated appVersion to z5-1.11 [Olimpiu Rob - [`c52e46ee`](https://github.com/eea/helm-charts/commit/c52e46eec58cd69e8ee2b86af0947dfaa2817911)]

### Version 0.1.6 - 27 August 2026
- Updated appVersion to z5-1.10 [Olimpiu Rob - [`9cf3781f`](https://github.com/eea/helm-charts/commit/9cf3781fdc53ff9cd3fee63d4f2aab26bb1f897c)]

### Version 0.1.5 - 26 August 2026
- Updated appVersion to z5-1.9 [Olimpiu Rob - [`526ed93d`](https://github.com/eea/helm-charts/commit/526ed93d7d5e02c93f55270b461999b602262cdd)]

### Version 0.1.4 - 26 August 2026
- Upgraded appVersion to z5-1.8 [Olimpiu Rob - [`f29f241d`](https://github.com/eea/helm-charts/commit/f29f241db05c47b87e92d2e1fc5add3eacf9a82a)]

### Version 0.1.3 - 12 August 2026
- Updated appVersion to z5-1.7 [Olimpiu Rob - [`72c360f7`](https://github.com/eea/helm-charts/commit/72c360f74a08ed2c76dc7361f9e973c5185b795a)]

### Version 0.1.2 - 12 August 2026
- Updated appVersion to z5-1.6 [Olimpiu Rob - [`215a1636`](https://github.com/eea/helm-charts/commit/215a16361c6cc9fbb9c54b9f6f3827d1fcc14937)]

### Version 0.1.1 - 11 August 2026
- Added betterleaks:allow to suppress false positives [Olimpiu Rob - [`df1c2bdb`](https://github.com/eea/helm-charts/commit/df1c2bdb2f4e34f1f492c219bc7949e3f5b0a36a)]

### Version 0.1.0 - 10 Aug 2026
- Initial release.
