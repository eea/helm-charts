# Reportnet BDR Registry Notifications

BDR Registry Notifications Service Chart for BDR

Security:
- `podSecurityContext` / `securityContext` - The image (>= 1.5.0) runs as uid/gid 1000: non-root, read-only root filesystem, all capabilities dropped, no privilege escalation, RuntimeDefault seccomp. No service account is created and its token is not mounted.
- Writable paths: `/tmp`, an emptyDir (`tmpSizeLimit`, default 256Mi), and the static files volume.
- The static files volume (`<fullname>-static`, served by Apache) must be writable by uid 1000: with `djangoCollectStatic: "yes"` the entrypoint refreshes it with the image's files at every start, and only logs a warning when it cannot. `fsGroup: 1000` takes care of it where the volume type supports it; on NFS, a volume written by the earlier (root) images has to be given to uid 1000 once (`chown -R 1000:1000`).
- `secretKey` - Django `SECRET_KEY`. Required with `inlineEnv`; with `inlineEnv: false`, the `envFrom` Secret must provide `SECRET_KEY`.
- Probes: the web server's are HTTP on `/healthz`; with `deploymentArgs` (the qcluster worker) the liveness probe checks the cluster with `manage.py qinfo` instead.

Network Policy:
- `networkPolicy.enabled` - Enable network policy. Defaults to false. In: the service port, only from the pods of the release whose `app.kubernetes.io/component` is in `networkPolicy.allowedComponents`. Out: DNS, the European cache registry, the BDR registry, Zope, PostgreSQL, Postfix and Redis/Valkey (`networkPolicy.redisComponent`) of the release, and HTTPS outside the cluster while `networkPolicy.httpsEgress` is on.
- `networkPolicy.allowedComponents` - Defaults to `apache`, `zope`, `cron-sync` and `helm-test` (the test pod, so `helm test` works with the policy on). `[]` for a release that serves nothing (the qcluster worker: with `deploymentArgs` set no test pod is rendered, it listens on no port).
- `networkPolicy.httpsEgress` - HTTPS (443) to anywhere outside the cluster (`0.0.0.0/0` except `global.clusterCidrs`, else `networkPolicy.clusterCidrs`). Defaults to true; set it to false when the parent chart allows the exact destinations itself.
- DNS goes to the pods matching `global.clusterDnsPodSelector` when the parent chart sets it, else to `k8s-app` `kube-dns` / `coredns` in `kube-system`.
- `networkPolicy.additionalIngress` - Additional ingress rules to be added to the default ones. Defaults to [].
- `networkPolicy.additionalEgress` - Additional egress rules to be added to the default ones. Defaults to [].
- `networkPolicy.spec` - Other NetworkPolicy spec keys; `podSelector`, `policyTypes`, `ingress` and `egress` are rejected (use the `additional*` lists). Defaults to {}.

External configuration:
- `envFrom` - Extra `envFrom` sources (ConfigMap/Secret references) added to the container. Kubernetes applies them in order, so later entries override earlier ones. Defaults to [].
- `inlineEnv` - Render the per-key application settings from this chart's values as inline `env` entries. Defaults to true, which preserves the previous behaviour.

Set `inlineEnv: false` when the application settings are supplied entirely
through `envFrom`. Kubernetes gives inline `env` precedence over `envFrom`,
and this chart ships non-empty defaults of its own:

```yaml
emailHost: postfix
redisHost: redis
```

Leaving `inlineEnv` enabled would let those silently mask the values coming
from your ConfigMap/Secret.

`UWSGI_PORT` is derived from `service.port` and is always rendered inline,
regardless of `inlineEnv`.

Example - all settings from an external ConfigMap and Secret:

```yaml
inlineEnv: false
envFrom:
  - configMapRef:
      name: my-notifications-env
  - secretRef:
      name: my-notifications-secrets
```

Because a parent chart cannot template a sub-chart's values, the referenced
names have to be written out in full here. Keeping the names fixed also means
the wiring does not change when the Secret is later supplied by an external
controller such as External Secrets or SealedSecrets.

## Releases

### Version 0.3.0 - 18 December 2026
- bdr.registry.notifications 1.5.1 (non-root uid 1000, read-only root filesystem, no capabilities, no SA token, emptyDir /tmp), NetworkPolicy by allowedComponents (no LDAP), required SECRET_KEY, BDR_REGISTRY_URL, removed unused MAIL_HOST/SITE_URL/ECR_ACCEPTED_COMPANIES_STATUS, TCP liveness, no test pod for the qcluster worker [Olimpiu Rob - [`3d9df965a`](https://github.com/eea/helm-charts/commit/3d9df965a65259f0fb26490a9dfcd8eea4e1c9c4)]

### Version 0.2.3 - 03 December 2026
- Added redisComponent to use for networkpolicy selector [Olimpiu Rob - [`b9fbd5133`](https://github.com/eea/helm-charts/commit/b9fbd5133902584c59a81166e0183c61b9261b88)]

### Version 0.2.2 - 08 September 2026
- Added support for envFrom to be used in parent charts [Olimpiu Rob - [`fa9d9fe7`](https://github.com/eea/helm-charts/commit/fa9d9fe72628fe477b56add9251ed6eae0a93670)]

### Version 0.2.1 - 15 April 2025
- Updated appVersion to 1.4.5 [Diana Boiangiu - [`68a4c5f`](https://github.com/eea/helm-charts/commit/68a4c5f96e785a8ed6188bc3f5892fcf6de37939)]

### Version 0.2.0 - 11 April 2025
- Updated appVersion to 1.4.3. [Diana Boiangiu - [`13dc5ed`](https://github.com/eea/helm-charts/commit/13dc5ed21698977a1af4ce367033b541f44f7944)]

### Version 0.1.10
- Fixed port for redis service egress.

### Version 0.1.9
- Allow egress to redis.

### Version 0.1.8
- Fixed component label in networkpolicy.

### Version 0.1.7
- Added networkpolicy template.

### Version 0.1.6
- Disabled probes when debugTail is enabled.

### Version 0.1.5
- Added debugTail to values.yaml.

### Version 0.1.4
- Added basic livenessprobe for qcluster operation.

### Version 0.1.3
- Added redisHost and redisPort env variables in deployment

### Version 0.1.2
- Added deploymentArgs to values.yaml

### Version 0.1.1
- Added Notifications Token env variable

### Version 0.1.0
- Initial release.
