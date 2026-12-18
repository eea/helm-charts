# Reportnet BDR Registry

BDR Registry Service Chart for BDR

Security:
- `podSecurityContext` / `securityContext` - The image (>= 1.10.0) runs as uid/gid 1000: non-root, read-only root filesystem, all capabilities dropped, no privilege escalation, RuntimeDefault seccomp. The service-account token is not mounted.
- Writable paths: `/tmp` and `/bdrreg/logs` (the audit log, `bdrAuditLogFile`) are emptyDirs (`tmpSizeLimit`, default 256Mi; `logsSizeLimit`, default none), and the static files volume.
- The static files volume (`<fullname>-static`, served by Apache) must be writable by uid 1000: the entrypoint refreshes it with the image's files at every start, and only logs a warning when it cannot. `fsGroup: 1000` takes care of it where the volume type supports it; on NFS, a volume written by the earlier (root) images has to be given to uid 1000 once (`chown -R 1000:1000`).
- `djangoMigrate` - `"yes"`: the entrypoint runs the database migrations at every start. Defaults to `"no"` (run `python manage.py migrate` in the pod after an upgrade).
- `secretKey` - Django `SECRET_KEY`. Required with `inlineEnv` (the image, >= 1.10.0, refuses to start without one outside DEBUG); with `inlineEnv: false`, the `envFrom` Secret must provide `SECRET_KEY`.
- `debug` - Django `DEBUG`. Defaults to `"False"`; never enable it in production.

Network Policy:
- `networkPolicy.enabled` - Enable network policy. Defaults to false. In: the service port, only from the pods of the release whose `app.kubernetes.io/component` is in `networkPolicy.allowedComponents`. Out: DNS, Zope, LDAP, PostgreSQL and Postfix of the release, and HTTPS outside the cluster while `networkPolicy.httpsEgress` is on.
- `networkPolicy.allowedComponents` - Defaults to `apache`, `zope`, `bdr-registry-notifications`, `european-cache-registry` and `helm-test` (the test pod, so `helm test` works with the policy on).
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
bdrServerUrl: https://replace.me/
emailHost: postfix
emailPort: "25"
```

Leaving `inlineEnv` enabled would let those silently mask the values coming
from your ConfigMap/Secret.

`BDR_REG_PORT` is derived from `service.port` and is always rendered inline,
regardless of `inlineEnv`.

Example - all settings from an external ConfigMap and Secret:

```yaml
inlineEnv: false
envFrom:
  - configMapRef:
      name: my-bdr-registry-env
  - secretRef:
      name: my-bdr-registry-secrets
```

Because a parent chart cannot template a sub-chart's values, the referenced
names have to be written out in full here. Keeping the names fixed also means
the wiring does not change when the Secret is later supplied by an external
controller such as External Secrets or SealedSecrets.

## Releases

### Version 0.3.0 - 18 December 2026
- reportek.bdr-registry 1.10.1 (non-root uid 1000, read-only root filesystem, no capabilities, no SA token, emptyDirs for /tmp and logs), NetworkPolicy by allowedComponents with egress to the release's services only, TCP probes, DJANGO_MIGRATE, ALLOWED_HOSTS only when set [Olimpiu Rob - [`204ea86cd`](https://github.com/eea/helm-charts/commit/204ea86cdcd666ce979e21ddfbc2f79f0263859c)]

### Version 0.2.2 - 03 December 2026
- Run with all capabilities dropped, DEBUG off by default, namespace-only ingress, require SECRET_KEY in inline mode, pinned helm test [Olimpiu Rob - [`bcacaa8c0`](https://github.com/eea/helm-charts/commit/bcacaa8c09c4c85da82de9d0bdca8a53f9556fde)]

### Version 0.2.1 - 08 September 2026
- Added support for envFrom to be used in parent charts [Olimpiu Rob - [`bc68dcfb`](https://github.com/eea/helm-charts/commit/bc68dcfb52d2099e165ebf7bbee8654f6201145e)]

### Version 0.2.0 - 11 April 2025
- Updated appVersion to 1.9.3. [Diana Boiangiu - [`9a351d5`](https://github.com/eea/helm-charts/commit/9a351d5d9434d147d3e4605f0f6fee01e8aa5757)]

### Version 0.1.7
- Updated appVersion to 1.8.11.

### Version 0.1.6
- Added support for custom network policies.

### Version 0.1.5
- Updated appVersion to 1.8.10

### Version 0.1.4
- Added missing authLdapServerUri to deployment template.

### Version 0.1.3
- Disabled probes when debugTail is enabled.

### Version 0.1.2
- Added debugTail flag.

### Version 0.1.1
- Updated appVersion to 1.8.9

### Version 0.1.0
- Initial release.
