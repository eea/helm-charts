# Reportnet BDR on python 3

The Business Data Repository is part of the Reportnet architecture. The Business Data Repository is like a bookshelf, with data reports on the environment as submitted to international clients.

The chart runs the `eeacms/reportek-bdr` image (Zope 6 on Python 3), with a ZEO server, Valkey for sessions, memcached for LDAP lookups, ClamAV and the local converters, the BDR registries, PostgreSQL, LDAP and Apache (which also proxies the webforms).

## Network Security Policies

This Helm chart deploys Kubernetes Network Policies to enhance the security of the BDR application. Every workload has its own policy, on by default (see below), restricting both its ingress and its egress: network traffic is only allowed if explicitly permitted. Policies cannot use hostnames: outside services are allowed by IP range (`ipBlock`) and port.

**Key Network Policy Configurations:**

*   **Instance Pods (`instance.networkPolicy` in `values.yaml`):** on by default. Applies to the Zope instances only (the cron jobs have their own policies, below).
    *   Ingress: only on the Zope port, from the pods of the release whose `app.kubernetes.io/component` is listed in `instance.networkPolicy.allowedComponents` (default: `apache`, `bdr-registry`, `bdr-registry-notifications`, `european-cache-registry`); more rules in `instance.networkPolicy.additionalIngress`. The `helm test` pods (labelled `app.kubernetes.io/component: test`) are admitted by no policy: to run `helm test`, add `test` to `instance.networkPolicy.allowedComponents` and to the `networkPolicy.allowedComponents` of `zeoserver`, `local-converters`, `clamav` and `ldap` (and `apache.networkPolicy.ingressFrom`, as a podSelector).
    *   Egress: built-in rules cover DNS (any pod of `kube-system`, or the pods of `global.clusterDnsPodSelector`), ZEO, the local converters, ClamAV, Valkey, memcached, the in-release LDAP, the registries and Postfix (25), plus RabbitMQ: any pod of the namespace `instance.networkPolicy.rabbitmq.namespace` (empty: the release namespace) on `instance.env.rabbitmqPort`, when `instance.env.rabbitmqEnabled`. Outside the cluster: the destinations `externalEgress.pods.zope` names (see "Egress outside the cluster" below), the ingress controllers' namespaces for sites served by this cluster (`instance.networkPolicy.egress.ingressControllers`), and any `instance.networkPolicy.egress.ipBlockRules` (none by default: EU Login is the `ec-europa` destination).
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



*   **Cron jobs (`cron.networkPolicy`):** on by default; one policy per kind of job, none accepting connections; zeopack's is rendered with the job, the sync jobs' whenever `synccronjobs` lists one, enabled or not (a job enabled later, or run by hand, never runs without it). zeopack (component `cron-zeopack`): out to DNS and ZEO only. Sync jobs (`cron-sync`): out to DNS and `cron.networkPolicy.syncTargets` (default: european-registry-sync on 5000 for the `sync-*` jobs, and bdr-registry-notifications on 12301, not its `-async` pods, for `notifications-fetch`: the services their `syncURL`s call; an entry selects by `component` and optionally `name`), plus `cron.networkPolicy.syncAdditionalEgress`. No cron job runs Zope code, so `cron` is not among the components this chart admits to ZEO, the converters and ClamAV.


*   **Valkey and memcached (`valkey.networkPolicy`, `memcached.networkPolicy`):** on by default. Neither has authentication, so only the Zope instances of the release may connect (plus the registry notifications for Valkey); no egress. Add other sources with `extraFrom` (a list of NetworkPolicy peers).

*   **Apache (`apache.networkPolicy`):** on by default. Port 80 is admitted from `apache.networkPolicy.ingressFrom`, set here to the `kube-system` and `traefik-system` namespaces (the subchart's default admits no one; each entry is a NetworkPolicy peer, so a `podSelector` on the `kube-system` one narrows it to the controller pods where their labels were checked (RKE2: `app.kubernetes.io/name: rke2-ingress-nginx`; a selector that matches no pod blocks the site)), and lets Apache out to DNS, Zope and the registries; outside the cluster only to `externalEgress.pods.apache` (the webforms), with `apache.networkPolicy.httpsEgress: false`. A proxied mailtrap (`apache.mailtrap`, `service: <release>-postfix-mailtrap`) needs a rule to the Postfix pods on 80.

*   **ZEO, local converters, ClamAV:** the subcharts' policies admit the `networkPolicy.allowedComponents` this chart sets for them (ZEO: `zope`, `cron-zeopack`; the local converters and ClamAV: `zope`). The subcharts' own default admits no one. `clamav.networkPolicy.nodeCidr` stays empty: 10.0.0.0/8 would admit every pod in the cluster.

*   **LDAP and PostgreSQL:** the `ldap` subchart's policy is on (`ldap.networkPolicy.enabled`) and admits its `networkPolicy.allowedComponents` (`zope`, `bdr-registry`) on 389/636; out: DNS, and 636 to the upstream LDAP only (`externalEgress.pods.ldap`, with `ldap.networkPolicy.ldapsEgress: false`). PostgreSQL admits only the registry pods (`postgresql.networkPolicy.allowedComponents`) and its backup job on 5432, and has no egress; the backup job may only reach DNS and PostgreSQL.

*   **The registries (`bdr-registry`, `bdr-registry-notifications`, `bdr-registry-notifications-async`, `european-registry`, `european-registry-sync`):** each subchart's policy is on (`<registry>.networkPolicy.enabled`). In: the service port, only from the components in its `networkPolicy.allowedComponents`: the BDR registry from Apache, Zope, the notifications and the European cache registry; the notifications from Apache, Zope and the `notifications-fetch` job (`cron-sync`); the `-async` worker from no one; `european-registry` from Apache (the `/syncfgas-health` and `/syncods-health` checks of `apache.registriesHealthChecks`: since 4.0.0 `check_sync` needs the API token, so the monitor sends `Authorization: <token>`, which Apache passes on), Zope and the notifications; `european-registry-sync` from the sync jobs only; each also admits its `helm test` pod (`helm-test`), except the `-async` worker, which has none (it listens on no port). Out: DNS and the pods of the release they call (PostgreSQL, Postfix, LDAP, Zope, Valkey, each other); outside the cluster only `externalEgress.pods.<registry>` (with `networkPolicy.httpsEgress: false`, set here). The options need the registry charts' releases that run the non-root images: older ones ignore them (any pod of the namespace in, HTTPS to anywhere out). Deploy these values only together with those releases (the `Chart.yaml` dependencies): the old European cache registry image (3.0.x) does not start with `logFile: ""`.

*   **Postfix:** the bundled chart's policy (`postfix.networkPolicy.enabled`) admits every pod of the namespace on 25 (in `dryrun` with `mailtrap.httpenabled`, also port 80 from any source); the chart has no setting to narrow it. Out: DNS, and the relay port (`mtpPort`, else 25) to `postfix.networkPolicy.relayEgressCidr` (default anywhere except 169.254.169.254); in `dryrun`, DNS only. The mailtrap UI is the `<fullname>-mailtrap` service (port 80).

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
  and the data volumes. `/tmp` is each pod's own emptyDir (`instance.tmpSizeLimit`, default 4Gi;
  past it the kubelet evicts the pod), no longer one ReadWriteMany PVC shared by
  every replica: one pod's spooled uploads cannot fill the others' `/tmp`. The
  old PVC `<fullname>-tmpdir-storage` is kept on upgrade (`resource-policy:
  keep`) and unused; delete it once the new pods run. An image that does not compile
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
  `postfix.securityContext`). Its chart (3.5.0) drops every capability but the
  seven postfix needs (`NET_BIND_SERVICE`, `SETUID`, `SETGID`, `SYS_CHROOT`,
  `CHOWN`, `FOWNER`, `DAC_OVERRIDE`) and mounts no service account token. The
  relay password (`postfix.mtpPass`) and the mailtrap UI's
  (`postfix.mailtrap.mtPasswd`) go into its Secret `<fullname>-secret`, read
  by `secretKeyRef`; `postfix.mtpPassExistingSecret` /
  `postfix.mailtrap.existingSecret` name a Secret of your own instead.
- PostgreSQL (`postgresql.podSecurityContext` / `postgresql.securityContext`,
  both containers): RuntimeDefault seccomp, non-root 1001:1001, no privilege
  escalation, all capabilities dropped, read-only root filesystem (writable:
  the data volume, emptyDirs on `/var/run/postgresql`, `/tmp` and
  `/dev/shm`), no service account token. fsGroup 1001 with `OnRootMismatch`:
  the kubelet changes the group of the volume's files only when its root does
  not already have it (a new volume).
- The registries (eeacms/reportek.bdr-registry >= 1.10.0,
  bdr.registry.notifications >= 1.5.0, european.cache.registry >= 4.0.0, and
  their charts' matching releases): non-root 1000:1000, read-only root
  filesystem, all capabilities dropped, no privilege escalation, RuntimeDefault
  seccomp, no service account token (no ServiceAccount of their own). Writable:
  `/tmp` (an emptyDir each), the BDR registry's `/bdrreg/logs` (its audit log,
  an emptyDir), the static files volumes and the European cache registry's
  settings volumes. See "The registries" below for the
  upgrade.
- None of the other in-scope pods mount a service account token.

## The registries

Three Django/Flask apps, five Deployments: the BDR registry, the registry
notifications (web, and `-async`, the qcluster worker) and the European cache
registry (`european-registry`, and `european-registry-sync`, which only the
sync jobs call). Their settings are `registries.*` (ConfigMaps and Secrets this
chart renders); the subcharts only wire them in (`envFrom`).

Upgrading to the non-root images (above), and to the matching chart releases
(the `Chart.yaml` dependencies, in the same upgrade: the old European cache
registry image crashes with `logFile: ""`, and the old charts ignore the
network policy options). Roll back promptly if the new pods do not become
ready: the old ones read the same ConfigMaps when they restart.

1. **Before the upgrade:**
   - **Check the outside addresses** with `scripts/check-egress.py` (see
     "Keeping the list current"): the registries go from HTTPS to anywhere to
     the destinations of `externalEgress.pods.<registry>`. Include the hosts of
     their `SENTRY_DSN` (`--host`): Sentry is the `eea-sentry` destination,
     and its address must be in the deployment's egress values.
   - **Give the health monitor its token.** `/syncfgas-health` and
     `/syncods-health` (Apache, to the European cache registry's
     `/log/check_sync`) answer 401 without `Authorization: <token>` from the
     moment the new pods serve (see the API token below; give the monitor
     its own token in the list).
   - **Back up the registries' databases.** The BDR registry's migration 0013
     (1.10.0) deletes the account passwords stored in its database (they are
     in LDAP only from then on), and cannot be undone.
   - **Check whether NFS squashes root**, for the chowns below: files written
     by the old (root) images show as uid 0, not 65534:
     `kubectl -n <ns> exec deploy/<release>-apache -- ls -ln /bdrreg/static /var/local/bdr.registry.notifications/static`.
     Squashed (65534), `chown` fails: use `chmod -R a+rwX` (as the files'
     owner, 65534) instead of the `chown`s below.
   - **The European cache registry's settings volumes**
     (`<release>-european-registry-settings`, `<release>-european-registry-sync-settings`,
     on `instance/extra`, where the overrides (`localsettings.py`) are kept)
     stay writable by uid 1000; fsGroup 1000 does it on volume types that
     support it, not on NFS. The app only reads `localsettings.py`, and a file
     uid 1000 cannot read stops it (with an unreadable directory, its
     overrides are silently ignored). On NFS, from the old pods (root, with
     `CHOWN`):
     `kubectl -n <ns> exec deploy/<release>-european-registry -- chown -R 1000:1000 /var/local/european.cache.registry/instance/extra`,
     and the same for `deploy/<release>-european-registry-sync`.
2. **After the upgrade:**
   - **Migrations** (first: the apps serve the new code on the old schema
     until they ran):
     - The BDR registry migrates at start only when
       `registries.bdrRegistry.config.djangoMigrate` is `"yes"` (default
       `"no"`): run
       `kubectl -n <ns> exec deploy/<release>-bdr-registry -- python manage.py migrate --noinput`.
     - The notifications: the web pod migrates at start when
       `registries.notifications.config.djangoMigrate` is `"yes"` (the quoted
       string; `yes` unquoted is a boolean and does not migrate); the `-async`
       worker never does (`DJANGO_MIGRATE: "no"` in
       `registries.notifications.async.config`), so the two do not migrate at
       once. Where it is `"no"` (the default), run
       `kubectl -n <ns> exec deploy/<release>-bdr-registry-notifications -- python manage.py migrate --noinput`.
     - The European cache registry runs `flask db upgrade` at every start;
       from 4.0.1 the pods starting together wait for each other (a Postgres
       advisory lock), and a failed upgrade is retried at the next start.
   - **The static files volumes** (`<release>-bdr-registry-static`,
     `<release>-bdr-registry-notifications-static`, which Apache serves under
     `/registry-static` and `/notifications-static`): the apps copy their
     static files there at every start (the notifications web pod with
     `DJANGO_COLLECT_STATIC: "yes"`), as uid 1000. They only log `WARNING:
     could not update the static files` when they cannot, and they skip every
     file whose copy there is newer than theirs: the old pods' copies (made
     at each of their starts) can be newer than the new images' files, and
     would stay. So empty both volumes (the apps write them again at their
     next start) and give the directories to uid 1000, from the Apache pod,
     which mounts both and runs as root with `CHOWN` (after the upgrade: an old
     pod restarting would copy its files again), then restart the two apps
     (the pages miss their scripts and styles until they are up):
     `kubectl -n <ns> exec deploy/<release>-apache -- sh -c 'for d in /bdrreg/static /var/local/bdr.registry.notifications/static; do find "$d" -mindepth 1 -delete && chown 1000:1000 "$d"; done'`,
     `kubectl -n <ns> rollout restart deploy/<release>-bdr-registry deploy/<release>-bdr-registry-notifications`.
- **The European cache registry's API token** (`registries.europeanRegistry.secrets.apiToken`,
  required by the chart) is needed on every route since 4.0.0, `/healthz` and
  `/log/check_sync` included (several comma-separated tokens are allowed: one
  per client, and for rotation); without one it refuses every request. Its
  clients send it: the notifications
  (`registries.notifications.secrets.ecrRegistryToken`), the sync jobs
  (`cron.syncTokens`), Zope (the registry's token in the ZODB, the
  RegistryManagement objects), and the monitor of `/syncfgas-health` and
  `/syncods-health` (`Authorization: <token>`, which Apache passes on).
- The registries' ConfigMaps and Secrets (`registries.*`) are read at start
  only, and a change to them alone does not restart the pods:
  `kubectl -n <ns> rollout restart deploy/<release>-<registry>` after one.
- `registries.europeanRegistry.config.logFile` defaults to `""` (stderr): the
  code directory is read-only.

## Sessions

The Zope sessions are in Valkey (Beaker, `instance.env.useBeakerSession`), keyed
by `SESSION_SECRET`. There is no sessions volume any more: the
`<release>-sessions-storage` PVC, its cleanup cron job and `BEAKER_PATH` /
`BEAKER_SECRET` were left from the file-based sessions and nothing read them.
The PVC has `helm.sh/resource-policy: keep`, so an upgrade leaves it behind:
delete it by hand once the upgrade is done
(`kubectl -n <namespace> delete pvc <release>-sessions-storage`).

## PostgreSQL

The registries' database is part of this chart (`templates/postgresql-*`, no
sub-chart): a single-replica StatefulSet `<fullname>` with the official
`postgres` image (`postgresql.image.tag`, 16.x on Debian 13).

- Data: the StatefulSet's PVC `data-<fullname>-0` (`postgresql.persistence`),
  mounted at `/var/lib/pgsql`; `PGDATA` is its `data` directory
  (`/var/lib/pgsql/data`). Not `/var/lib/postgresql`: the image declares
  `/var/lib/postgresql/data` a volume, and containerd mounts an empty one
  there. The server runs as 1001:1001, which must own that directory.
- `postgresql.conf` and `pg_hba.conf` come from a ConfigMap (server defaults,
  plus `postgresql.config`). Every connection needs a password, the local
  socket included. The method is `md5`, as with Bitnami: passwords stored as
  SCRAM (every one set on PostgreSQL 14 or later) log in with SCRAM, and one
  still stored as MD5 by an older server keeps working.
- `postgresql.auth.*` and the Secret only initialise an empty data directory:
  superuser `postgres`, then the `username` role (not a superuser) owning
  `database`. Change passwords afterwards with `ALTER ROLE`.
- In: 5432 from the pods of this release whose `app.kubernetes.io/component`
  is in `postgresql.networkPolicy.allowedComponents` (the registries). Out:
  nothing. The pod mounts no service account token and its root filesystem is
  read-only.
- The init container `prepare` runs before the server, on an existing data
  directory: it starts the server on a private socket only, and in every
  database
  - stops (the pod stays in `Init:Error` / `Init:CrashLoopBackOff`, the
    reason in its log) if the database uses an extension the image does not
    ship;
  - when the image's glibc collation version is not the one the database was
    built with (a new Debian release, e.g. from Debian 12 images), rebuilds
    its indexes (`REINDEX DATABASE`) and records the new version. Text indexes
    are sorted by that collation. Otherwise it prints "nothing to do".

  It connects as `postgres` to databases the registries' roles own, so it
  overrides the options an owner may set on its database (see Backups), looks
  up functions in the system catalog first, and never reads a database's name
  as connection options.

  Its log: `kubectl -n <ns> logs <fullname>-0 -c prepare`.
- A pod that never became ready (a failed `prepare`, a bad setting) is not
  replaced by a later upgrade that fixes it: Kubernetes waits for it. Delete
  it after the upgrade: `kubectl -n <ns> delete pod <fullname>-0`.

### Backups

With `postgresql.backup.enabled` (default on), the CronJob `<fullname>-backup`
dumps the whole server (every database, the roles and their passwords) on
`postgresql.backup.schedule` (default daily at 01:30, cluster time) to the PVC
`<fullname>-backup`, as the directory `<fullname>-<UTC time>`:
`globals.sql.gz` (the roles: `pg_dumpall --globals-only`) and, for every
database, `NNN.dump` (`pg_dump`, custom format) and `NNN.name` (its name).

- A dump only counts once it is complete: it is written as `.partial`, every
  archive is checked (`pg_restore -l`), the file `complete` (the number of
  databases) is written last and only then is it renamed.
- After each complete dump the oldest are deleted, down to
  `postgresql.backup.keep` (default 7), except the largest scheduled dump,
  which is always kept: if the database ever came back empty (a lost volume),
  its small dumps cannot push the last full one out. After a large deletion
  of data, an old large dump therefore stays until a larger one replaces it.
  A failed run deletes nothing. The volume
  (`postgresql.backup.persistence.size`, default 5Gi) needs room for
  `keep` + 2 dumps. Single-file dumps of chart 1.1.8 and earlier
  (`<fullname>-<UTC time>.sql.gz`) are rotated with them.
- The dump files can be read by their owner (1001) only: they hold every
  role's password hash, and all of the registries' data.
- A database that allows no connections (`ALTER DATABASE … ALLOW_CONNECTIONS
  false`) cannot be dumped: the job dumps the others, then fails, naming it,
  and deletes nothing.
- The PVC is kept on uninstall (`helm.sh/resource-policy: keep`).
- A connection that stalls between the nodes fails within about two minutes
  (TCP keepalives on the job's side, keepalives and `tcp_user_timeout` on the
  server's) instead of hanging until `activeDeadlineSeconds`; the server also
  drops the session, and its locks, of a client that is gone.
- The job runs with the database's security settings (1001, read-only root
  filesystem, no capabilities, no token) and connects as `postgres` with the
  Secret's admin password. Its NetworkPolicy lets it out to DNS and the
  database only; the database's lets it in.
- The databases belong to the registries' roles, and an owner may set options
  on its database (`ALTER DATABASE … SET`) that apply to every session in it.
  The job's, the restore's and `prepare`'s sessions override the ones that
  would change what they do (`role`, `default_transaction_read_only`,
  `search_path`, the timeouts, `exit_on_error`).
- Only the scheduled dumps (`<fullname>-<UTC time>`) are rotated.
  `<fullname>-prerestore-*` and `<fullname>-premigration-*` dumps are never
  deleted.
- A dump before an upgrade, by hand:
  `kubectl -n <ns> create job --from=cronjob/<fullname>-backup <fullname>-backup-manual`.
  It counts as a scheduled dump: it is rotated like them.

### Restore

Set `postgresql.restore.file` to the name of a dump in the backup volume
(see the backup job's log for the names) and upgrade. The Job
`<fullname>-restore-<hash>`:

1. checks the dump (the file `complete` and every archive; for a `.sql.gz`,
   gzip and `pg_dumpall`'s closing line);
2. dumps the current state, as `<fullname>-prerestore-<UTC time>`;
3. stops new connections to the databases (except `postgres` and
   `template1`) and closes the open ones, then ends any other session on
   `postgres` and `template1` (the restore drops and recreates `postgres`
   too; a session left by a client that is gone, such as a deleted Job,
   would block that);
4. drops every database in the dump except `template1` and restores the
   roles. The `postgres` role keeps its current password (the Secret's); the
   other roles get the passwords they had when the dump was made;
5. recreates each database, with its settings, comment and privileges, as
   `postgres`, then loads its objects and data as their owners
   (`pg_restore --use-set-session-authorization`): a function a registry's
   role wrote, in a CHECK constraint, an index or a default, runs with that
   role's rights, never as `postgres`. `template1`'s objects are replaced.

It goes on with the other databases after an error, then fails on any error
except the two the roles' dump always gives about the `postgres` role.
Connections are allowed again in every case.

A single-file `pg_dumpall` dump (`.sql.gz`: chart 1.1.8 and earlier) is
loaded as it is, in one `psql` session as `postgres`. Functions the
databases' owners wrote then run as `postgres` during the load (the log
warns about it): restore one only if no registry role could have been
misused before it was made.

The Job waits up to 5 minutes for the server and is not retried; read its log
(`kubectl -n <ns> logs job/<fullname>-restore-<hash>`). A restored dump is
marked in the backup volume (`.restored-<name>`, or `.restored-<name>-<id>`
with `postgresql.restore.id`), and a dump is restored once per id. The `<hash>`
covers everything the Job is made of (dump, id, chart version, image,
security settings, resources): a Job cannot be changed, so an upgrade that
changes any of them creates a new Job instead of failing, and that Job finds
the marker and does nothing. Remove `postgresql.restore.file` afterwards: the
next upgrade deletes the Job. To restore the same dump again, set
`postgresql.restore.id` to a new value (e.g. the date) and upgrade. The
registries lose their connections during the restore and reconnect; to keep
them from writing to a half-restored database, scale them to 0 first.

### Moving from the Bitnami sub-chart

Earlier versions of the chart used Bitnami's `postgresql` chart (no longer
maintained), with a StatefulSet of the same name, `<fullname>`. Its data
directory is the `data` directory of the same PVC, `data-<fullname>-0`, owned
by 1001: the new StatefulSet picks it up as it is. The Service and the Secret
(same keys) keep their names. In the values, `postgresql.primary.*` becomes
`postgresql.*` (`persistence`, `resources`).

1. With Bitnami still running, dump its server: apply the one-off Job in
   `premigration-backup-<env>.yaml` (kept with the environment values, not in
   this chart). Check first that its namespace and release name
   (`meta.helm.sh/release-name`) are the release's: `helm -n <ns> list`. Its
   pod carries `<fullname>-client: "true"`, which Bitnami's NetworkPolicy
   lets in, and writes the dump `<fullname>-premigration-<UTC time>` to the PVC
   `<fullname>-backup`, created with this release's Helm ownership metadata
   so that the upgrade adopts it as the backup volume. Wait for the Job to
   complete and check its log. It is a safety copy: the migration itself
   keeps the data in place, and the registries keep writing after the dump
   unless they are scaled to 0 first.
2. Before the upgrade, delete the Bitnami StatefulSet (its selector cannot
   change, so Helm cannot update it) and wait for its pod to be gone. The PVC
   stays:
   `kubectl -n <ns> delete statefulset <fullname> --wait` and
   `kubectl -n <ns> wait --for=delete pod/<fullname>-0 --timeout=120s`.
   The upgrade creates the new StatefulSet and removes the headless Service
   `<fullname>-hl` and the ServiceAccount.
3. Run the upgrade. Bitnami's image was Debian 12 (glibc 2.36): on its first
   start the pod's `prepare` init container reindexes every database, which
   takes a few seconds for the registries' databases. Its log may start with
   crash recovery (`database system was not properly shut down`): Bitnami's
   pod was stopped without a clean shutdown, and PostgreSQL replays its
   write-ahead log, as after any crash; nothing committed is lost.

4. Bitnami created the `postgresql.auth.username` role with `CREATEDB`;
   the registries do not need it. Take it away (the chart's own new roles
   never get it), as `postgres` in the database pod:
   `ALTER ROLE <username> NOCREATEDB;` The same holds for any other registry
   role created with it (`SELECT rolname FROM pg_roles WHERE rolcreatedb`).

Going back to the Bitnami chart (a rollback) needs step 2 again. Its server
(glibc 2.36) then runs on indexes built for 2.41, the mismatch the reindex
exists to avoid: every database needs `REINDEX DATABASE` and
`ALTER DATABASE … REFRESH COLLATION VERSION` again. Bitnami's server only
warns about it. Without a shell in the pod, restoring the premigration dump
into the Bitnami server is the other way back.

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
| `site` | 443 | Zope: its `webq_url`. The registries: the BDR site's frame, side menu and API |
| `webforms` | 443 | Zope and Apache: the webforms |
| `converters` | 443 | Zope: QA, remote conversions, QA result files |
| `eea-rod` | 443 | Zope: ROD (obligations, countries) |
| `webforms-http` | 80 | Apache: the webforms (http) |
| `eionet-ldap` | 636 | LDAP: the replication (`ldap.syncURL`) |
| `ec-europa` | 443 | Zope: EU Login. The European cache registry: the licensing services. Pin the Commission's address block, not single addresses: they move between its sites |
| `eea-discomap` | 443 | The European cache registry: the stocks (`stocksApiUrl`, the `sync-stocks` job) |
| `eea-dd` | 80, 443 | Zope: the Data Dictionary (schemas, vocabularies). An address, like `eea-sentry` |
| `eea-sentry` | 443 | Zope and the registries: error reports (their Sentry DSN). See below on why it is an address |

Per deployment, e.g. `converters` with the converters its ZODB uses, `site`
with its own hostname and `webforms` with the webforms it serves. Apache can
have several webforms (`apache.defaultWebformsUrl`, `apache.webforms[]`): the
render fails while one of their URLs uses a port none of Apache's destinations
has (it would be blocked) or, with `restricted`, a host none of them lists;
add the host to `webforms-http` (or another destination) then.

Several EEA sites share one front proxy address, so
allowing it reaches every site behind it: restricted is narrower than
"anywhere", not exact.

The pods with a list: `zope`, `apache`, `ldap`, and the registries
(`bdr-registry`, `notifications`, `notifications-async`, `european-registry`,
`european-registry-sync`: the BDR site they call, `site`, plus, for
the European cache registry, `ec-europa` and `eea-discomap`; all of them
`eea-sentry`; with `ingressControllers: true` for the site where this cluster
serves it). Apache, LDAP and the registries only lose their own "anywhere" rule
with `apache.networkPolicy.httpsEgress: false`,
`ldap.networkPolicy.ldapsEgress: false` and `<registry>.networkPolicy.httpsEgress: false`
(set here), which need the subchart releases that have these options: older
ones ignore them and keep HTTPS / LDAPS to anywhere. That matters only
restricted: open, their `-outside` policies allow the same ports to anywhere.

Not in it, on purpose: the in-cluster services, ClamAV's signature updates (Cloudflare: the
clamav subchart keeps HTTPS to anywhere), Postfix's relay (the postfix chart
allows the relay port to anywhere itself, `postfix.networkPolicy.relayEgressCidr`).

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
`externalEgress.pods.<pod>.ingressControllers: true`: on by default for Apache (it proxies the webforms, the test webforms on the production cluster).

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
`kube-system`. Helm passes `global` to the subcharts: rn-apache (>= 0.4.1),
rn-bdr-ldap (>= 0.1.8) and rn-clamav (>= 1.0.4) apply it too, as do the
registry charts' non-root releases (older ones, and the registries while it is
empty, select the `k8s-app` label themselves); postfix keeps any pod of
`kube-system`.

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

Apache sets no security headers of its own (`apache.securityHeaders: false`,
rn-apache >= 0.4.2): the ingress's policy is the site's only one. With both,
browsers would enforce both, and Apache's `Header set` would also replace the
policy Zope sends for files it serves sandboxed (uploaded HTML and XML).
`apache.sentryReportUri` is not used while Apache's headers are off.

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

Each environment is deployed with three values files, on top of this chart's
`values.yaml` (which Helm loads by itself):

- `values-<env>-egress.yaml`: everything about the environment's egress
  outside the cluster: the hosts and addresses (`cidrs`) of every
  `externalEgress` destination, for that environment's cluster. Private: the
  chart is public and has neither. Required while
  `externalEgress.restricted` is true (the render fails without the
  addresses), and read by `scripts/check-egress.py`.
- `values-<env>.yaml`: the environment's settings (hostnames, resources,
  RabbitMQ namespace, the `synccronjobs` list, ...). No credentials.
- `values-<env>-secrets.yaml`: the credentials only, kept out of version control
  and readable only by its owner (`chmod 600`).

In this order, the secrets file last so that its values win:

```sh
helm upgrade --install <release> ./bdr-py3 -n <namespace> \
  -f values-<env>-egress.yaml -f values-<env>.yaml -f values-<env>-secrets.yaml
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
ingress:
  cspReportUri: "..."           # optional: the CSP reports' Sentry endpoint, with
                                # a client key of its own (see "Response headers")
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
`postgres-password` and `password` keys. Admin ingress
auth similarly accepts `apache.adminAuth.existingSecret` with `auth` (nginx)
and `users` (Traefik) keys, or a deploy-time `htpasswd` value.

### Admin paths from the VPN only

`ingress.adminPaths` (`/registry/admin`, `/notifications/admin`) are their own
Ingress, with basic auth. `ingress.adminSourceRanges` (CIDRs: a list, or a
comma-separated string) also restricts them to those sources, checked first:
nginx's `whitelist-source-range` answers 403 to any other source, Traefik's
`ipAllowList` (gatewayAPI mode) likewise. The chart holds no addresses: set the
VPN's ranges in the environment's values. Rendering fails on an entry that is
not a CIDR, whose prefix is shorter than /8 (IPv4) or /32 (IPv6), or an IPv6
one in `::/16` (`::ffff:0:0/96`, the IPv4-mapped addresses, is `0.0.0.0/0`
to the controller).

- Do not copy the CIDR list of other EEA charts unchanged: it usually holds
  the cluster's node and load-balancer network (public traffic can arrive
  from it) and sometimes the pod network, which turn the list into one that
  lets everyone in.
- Check after deploying, from a connection that is **not** on the VPN: an
  admin path must answer 403 (the source range), not 401 (basic auth). A 401
  means the controller does not see the client's address, and the list does
  nothing.
- Any path under `/registry/` or `/notifications/` (the admin paths' parents)
  that was encoded twice, such as `/registry/%2561dmin/`, gets a 404. Apache
  proxies those paths without re-encoding them (`[NE]`), so the registry
  would decode it once more into an admin path that never met the admin
  route's checks. With nginx, the main Ingress refuses a path that still
  holds a `%` after nginx's decoding; in gatewayAPI mode the Traefik
  Middleware `<fullname>-admin-decode-guard` on the main route replaces a
  path holding `%25` with one Apache answers 404 from its static directory.
  A literal `%` (`%25`) in such a path is refused as well.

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

### Version 1.4.5 - 30 December 2026
- Automated release of [eeacms/reportek-bdr:6.4-7](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`f325e11e8`](https://github.com/eea/helm-charts/commit/f325e11e86d93f21e5b232f4592d0b2099d3df7d)]

### Version 1.4.4 - 30 December 2026
- Automated release of [eeacms/reportek-bdr:6.4-6](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`07b6e9e42`](https://github.com/eea/helm-charts/commit/07b6e9e42747b29b036af172dcb7dad8d42bf071)]

### Version 1.4.3 - 28 December 2026
- Updated rn-apache to 0.4.3 [Olimpiu Rob - [`18ca4a17a`](https://github.com/eea/helm-charts/commit/18ca4a17ae8c21b0ce45e00d3553afbd6a5b977d)]

### Version 1.4.2 - 28 December 2026
- Automated release of [eeacms/reportek-bdr:6.4-5](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`4a5cee63f`](https://github.com/eea/helm-charts/commit/4a5cee63fadae2293941072f7adb9cd4f10fc307)]

### Version 1.4.1 - 22 December 2026
- valkey.auth: a new password (or another existingSecret / key) restarts Valkey and the Zope instances together (checksum/valkey-auth on both pod templates); before, neither restarted, and a Zope restart alone left it with the new password while Valkey kept the old one [Olimpiu Rob - [`f6d79a7d1`](https://github.com/eea/helm-charts/commit/f6d79a7d16929e30f24885be4823933fb77848bd)]

### Version 1.4.0 - 21 December 2026
- externalEgress: destinations named per service (adds eea-dd, eea-sentry); hosts and addresses moved to each deployment's egress values file; pods' destination lists fixed in the chart; check-egress.py warns about overridden lists [Olimpiu Rob - [`1320a8d1c`](https://github.com/eea/helm-charts/commit/1320a8d1c529f3312430a45c727d76fe50338ba3)]

### Version 1.3.1 - 18 December 2026
- Automated release of [eeacms/reportek-bdr:6.4-3](https://github.com/eea/eea.docker.reportek.bdr-instance/releases) [EEA Jenkins - [`c44af4e0c`](https://github.com/eea/helm-charts/commit/c44af4e0c907edf354382a184e0b7c669ce3e576)]

### Version 1.3.0 - 18 December 2026
- non-root registries (bdr-registry 1.10.1, notifications 1.5.1, european.cache.registry 4.0.1) with their own NetworkPolicies and pinned external egress, required registry API token, notifications get BDR_REGISTRY_URL and the async worker does not migrate, LDAP no longer admits the notifications, registry upgrade steps in the README, subchart updates [Olimpiu Rob - [`b198fd0d7`](https://github.com/eea/helm-charts/commit/b198fd0d7a6e4de773cc8fe4defdccfda0a0a234)]

### Version 1.2.0 - 17 December 2026
- own PostgreSQL replacing Bitnami, per-pod NetworkPolicies with pinned external egress, VPN-only admin paths, single ingress CSP with Sentry reporting, emptyDir /tmp, subchart updates [Olimpiu Rob - [`7daad9a19`](https://github.com/eea/helm-charts/commit/7daad9a1904d822c69a1a572863eecb1d9bf4ee5)]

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
