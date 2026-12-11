# Reportnet BDR on python 3

The Business Data Repository is part of the Reportnet architecture. The Business Data Repository is like a bookshelf, with data reports on the environment as submitted to international clients.

The chart runs the `eeacms/reportek-bdr` image (Zope 6 on Python 3), with a ZEO server, Valkey for sessions, memcached for LDAP lookups, ClamAV and the local converters, the BDR registries, PostgreSQL, LDAP, Apache and the webforms proxy.

## Network Security Policies

This Helm chart deploys Kubernetes Network Policies to enhance the security of the BDR application. Every workload has its own policy, on by default (see below), restricting both its ingress and its egress: network traffic is only allowed if explicitly permitted. Policies cannot use hostnames: outside services are allowed by IP range (`ipBlock`) and port.

**Key Network Policy Configurations:**

*   **Instance Pods (`instance.networkPolicy` in `values.yaml`):** on by default. Applies to the Zope instances only (the cron jobs have their own policies, below).
    *   Ingress: only on the Zope port, from the pods of the release whose `app.kubernetes.io/component` is listed in `instance.networkPolicy.allowedComponents` (default: `apache`, `bdr-registry`, `bdr-registry-notifications`, `european-cache-registry`); more rules in `instance.networkPolicy.additionalIngress`. The `helm test` pods (labelled `app.kubernetes.io/component: test`) are admitted by no policy: to run `helm test`, add `test` to `instance.networkPolicy.allowedComponents` and to the `networkPolicy.allowedComponents` of `zeoserver`, `local-converters`, `clamav` and `ldap` (and `apache.networkPolicy.ingressFrom`, as a podSelector).
    *   Egress: built-in rules cover DNS (any pod of `kube-system`, by namespace only), ZEO, the local converters, ClamAV, Valkey, memcached, the in-release LDAP, the registries and Postfix (25), plus RabbitMQ: any pod of the namespace `instance.networkPolicy.rabbitmq.namespace` (empty: the release namespace) on `instance.env.rabbitmqPort`, when `instance.env.rabbitmqEnabled`. `instance.networkPolicy.egress` adds the rest (default: 443 and 80 outside the cluster, for XMLCONV, UNS, ROD, DD, Sentry, ...).
    *   `global.clusterCidrs` (shared with the subcharts, rn-apache included; default `10.42.0.0/16`, `10.43.0.0/16`, `169.254.0.0/16`: RKE2's pod and service networks and link-local addresses) is added to the `except` list of every `ipBlock` in `ipBlockRules` and `rawRules` whose range contains it, so `0.0.0.0/0` means "outside the cluster". The webforms proxies and the sync jobs' extra egress use it too.

    A list set in an environment's values replaces the chart's default list instead of adding to it, so repeat any default rule you still need. You can configure egress rules in two ways:

    1. Using `ipBlockRules`: Define IP-based rules with specific ports for each CIDR block:
    ```yaml
    instance:
      networkPolicy:
        egress:
          ipBlockRules:
            - cidr: 10.50.4.0/24  # Legacy service network
              ports:
                - protocol: TCP
                  port: 443     # HTTPS
                - protocol: TCP
                  port: 80      # HTTP
            - cidr: 10.50.5.0/24  # Another network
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



*   **Cron jobs (`cron.networkPolicy`):** on by default; one policy per kind of job, rendered with the jobs, none accepting connections. zeopack (component `cron-zeopack`): out to DNS and ZEO only. Sessions cleanup (`cron-sessions-cleanup`): no traffic at all (it only deletes files on the sessions volume). Sync jobs (`cron-sync`): out to DNS and `cron.networkPolicy.syncTargets` (default: `european-cache-registry` on 5000, `bdr-registry-notifications` on 12301, the services their `syncURL`s point at), plus `cron.networkPolicy.syncAdditionalEgress`. No cron job runs Zope code, so `cron` is not among the components this chart admits to ZEO, the converters and ClamAV.


*   **Valkey and memcached (`valkey.networkPolicy`, `memcached.networkPolicy`):** on by default. Neither has authentication, so only the Zope instances of the release may connect (plus the registry notifications for Valkey); no egress. Add other sources with `extraFrom` (a list of NetworkPolicy peers).

*   **Webforms proxy (`webformsNetworkPolicy`):** on by default. Ingress on the proxy port from `webformsNetworkPolicy.ingressFrom` only (default: the `kube-system` namespace, RKE2's ingress-nginx, and `traefik-system`, the Traefik gateway); egress only to DNS and HTTPS outside the cluster (`global.clusterCidrs` excepted). With `upstream.sslVerify: true` nginx verifies the upstream certificate against the public CA bundle.

*   **Apache (`apache.networkPolicy`):** on by default. Port 80 is admitted from `apache.networkPolicy.ingressFrom`, set here to the `kube-system` and `traefik-system` namespaces (the subchart's default admits no one), and lets Apache out to DNS, Zope, the registries and HTTPS outside the cluster; `additionalEgress` adds HTTP outside the cluster for the webforms upstreams. A proxied mailtrap (`apache.mailtrap`, `service: <release>-postfix-mailtrap`) needs a rule to the Postfix pods on 80.

*   **ZEO, local converters, ClamAV:** the subcharts' policies admit the `networkPolicy.allowedComponents` this chart sets for them (ZEO: `zope`, `cron-zeopack`; the local converters and ClamAV: `zope`). The subcharts' own default admits no one. `clamav.networkPolicy.nodeCidr` stays empty: 10.0.0.0/8 would admit every pod in the cluster.

*   **LDAP and PostgreSQL:** the `ldap` subchart's policy is on (`ldap.networkPolicy.enabled`) and admits its `networkPolicy.allowedComponents` (`zope`, `bdr-registry`, `bdr-registry-notifications`) on 389/636; out: DNS and 636 (the sync). PostgreSQL admits only the registry pods on 5432 (`postgresql.primary.networkPolicy`), and its egress is limited to DNS (`allowExternalEgress: false`).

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
  init container. The cron containers also have
  a read-only root filesystem (a `/tmp` emptyDir); the Zope container does not
  (its entrypoint edits `/opt/zope/etc` and Zope compiles translations into the
  image).
- Valkey runs as 999:1000 and memcached as 11211, with the same restrictions
  (`valkey.securityContext`, `memcached.securityContext`). With
  `valkey.persistence.enabled` the Valkey Deployment uses the `Recreate`
  strategy, so the old pod releases its ReadWriteOnce volume before the new
  one starts; sessions are kept, but Valkey is unreachable while it restarts.
  Without persistence a restart drops all sessions (users log in again).
- The webforms proxy's nginx runs as the image's `nginx` user (101:101) with
  no capabilities and a read-only root filesystem (emptyDirs on
  `/var/cache/nginx`, `/var/run` and `/tmp`).
- Postfix (bundled chart) starts as root: it gets RuntimeDefault seccomp and
  no privilege escalation (`postfix.podSecurityContext` /
  `postfix.securityContext`), and keeps its capabilities. Its chart (3.3.1+)
  mounts no service account token.
- None of the other in-scope pods mount a service account token. The registry
  charts (out of scope) still do: the notifications Deployments through their
  own ServiceAccounts, the European registry through `default`.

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

- `instance.existingSecret`, containing `BEAKER_SECRET`, `SESSION_SECRET`,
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

### Version 1.1.0 - 11 December 2026
- Hardening: ingress only from the pods that need it (subcharts get allowedComponents/ingressFrom), egress limited with global.clusterCidrs excluded, DNS to any kube-system pod, RabbitMQ by namespace (instance.networkPolicy.rabbitmq.namespace), Zope to postfix :25, per-cron policies and read-only roots (zeopack, sessions-cleanup, sync), sync job tokens can come from cron.syncTokens, runAsNonRoot and read-only root for memcached/valkey/webforms (nginx 1.31.11, uid 101), no root init container, postfix 3.3.2 (no token, dryrun egress DNS only), Graylog, mailTrap and defaultNetworkPolicyDeny removed, subcharts rn-zeoserver 0.3.3, rn-local-converters 0.1.17, rn-clamav 1.0.3, rn-bdr-ldap 0.1.6, rn-apache 0.3.4 [Olimpiu Rob - [`f0b452560`](https://github.com/eea/helm-charts/commit/f0b452560b746a0edd27268016dc66063ca75336)]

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
