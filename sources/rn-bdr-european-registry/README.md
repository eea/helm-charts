# Reportnet BDR European Registry

BDR European Registry Service Chart for BDR

Security:
- `podSecurityContext` / `securityContext` - The image (>= 4.0.0) runs as uid/gid 1000: non-root, read-only root filesystem, all capabilities dropped, no privilege escalation, RuntimeDefault seccomp. The service-account token is not mounted.
- Writable paths: `/tmp`, an emptyDir (`tmpSizeLimit`, default 256Mi): the migrations marker (`STATE_DIR`) and gunicorn's control socket; and the settings volume (`<fullname>-settings`, `instance/extra`: `localsettings.py` and the overrides kept there), kept writable for them.
- The settings volume: the app only reads `localsettings.py`, but uid 1000 must be able to: a file it cannot read stops the container (`PermissionError`), and a directory it cannot read is skipped silently (the `PATCH_*` / `OVERRIDE_*` overrides in it are then ignored; `GET /patches` shows the values in use). `fsGroup: 1000` takes care of it where the volume type supports it; on NFS, a volume written by the earlier (root) images has to be given to uid 1000 once (`chown -R 1000:1000`).
- `logFile` - Defaults to `""` (stderr only); a relative path would be in the read-only code directory.
- Since 4.0.0 every route, `/healthz` included, needs the API token (`apiToken`, several comma-separated tokens allowed), and the image refuses all requests when it is not set: the probes stay TCP.

Network Policy:
- `networkPolicy.enabled` - Enable network policy. Defaults to false. In: the service port, only from the pods of the release whose `app.kubernetes.io/component` is in `networkPolicy.allowedComponents`. Out: DNS, the European cache registry, the BDR registry (`bdrApiUrl`, `bdrHost`), Zope, PostgreSQL and Postfix of the release, and HTTPS outside the cluster while `networkPolicy.httpsEgress` is on.
- `networkPolicy.allowedComponents` - Defaults to `apache`, `zope`, `bdr-registry-notifications`, `cron-sync` and `helm-test` (the test pod, so `helm test` works with the policy on).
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
dbHost: postgres
dbName: ecr
dbUser: ecr
mailServer: postfix
```

Leaving `inlineEnv` enabled would let those silently mask the values coming
from your ConfigMap/Secret.

`PORT` is derived from `service.port` and is always rendered inline,
regardless of `inlineEnv`.

Example - all settings from an external ConfigMap and Secret:

```yaml
inlineEnv: false
envFrom:
  - configMapRef:
      name: my-european-registry-env
  - secretRef:
      name: my-european-registry-secrets
```

Because a parent chart cannot template a sub-chart's values, the referenced
names have to be written out in full here. Keeping the names fixed also means
the wiring does not change when the Secret is later supplied by an external
controller such as External Secrets or SealedSecrets.

## Releases

### Version 1.1.0 - 18 December 2026
- european.cache.registry 4.0.1 (non-root uid 1000, read-only root filesystem, no capabilities, no SA token, emptyDir /tmp, writable settings volume), NetworkPolicy by allowedComponents (Apache for the check_sync health checks), required API token, LOG_FILE to stderr by default, BDR_HELP_DESK_MAIL name fixed, removed unused MAIL_SUPPRESS_SEND [Olimpiu Rob - [`e5b02e121`](https://github.com/eea/helm-charts/commit/e5b02e121af833aa212cef48ce39be93957928bf)]

### Version 1.0.6 - 12 November 2026
- Updated appVersion to 3.0.7 [Diana Boiangiu - [`732c65752`](https://github.com/eea/helm-charts/commit/732c65752afe21b09047345202a594066e22a6e8)]

### Version 1.0.5 - 08 September 2026
- Added support for envFrom to be used in parent charts [Olimpiu Rob - [`a08eb9f4`](https://github.com/eea/helm-charts/commit/a08eb9f4aa5d95cc7f83f5337f467b101019caa8)]

### Version 1.0.4 - 13 July 2026
- Updated appVersion to 3.0.5 [Diana Boiangiu - [`3c9ed49b`](https://github.com/eea/helm-charts/commit/3c9ed49b09440d33ec34e9d0db49f55b49399c0f)]

### Version 1.0.3 - 25 March 2026
- Updated appVersion to 3.0.4 [Diana Boiangiu - [`0ba4c9e1`](https://github.com/eea/helm-charts/commit/0ba4c9e1e7b74ac15559e9c4076c15824a520fe0)]

### Version 1.0.2 - 24 March 2026
- Updated appVersion to 3.0.3 [Diana Boiangiu - [`88d7db53`](https://github.com/eea/helm-charts/commit/88d7db53c8d2957894ccf9bcbaa0c21036f03a7c)]

### Version 1.0.1 - 16 March 2026
- Updated appVersion to 3.0.2 [Diana Boiangiu - [`127e21d9`](https://github.com/eea/helm-charts/commit/127e21d9aae47be10ad5ff0b1a6d3c3ef29078d9)]

### Version 1.0.0 - 10 February 2026
- Updated appVersion to 3.0.0 [Diana Boiangiu - [`db7685da`](https://github.com/eea/helm-charts/commit/db7685da41b47d8440f5d603007a7cba0366bb47)]

### Version 0.1.17 - 02 February 2026
- Updated appVersion to 2.5.5 [Diana Boiangiu - [`010bb02b`](https://github.com/eea/helm-charts/commit/010bb02bd9cb45b99a6daa6cc31395cbc8639cd8)]

### Version 0.1.16 - 15 October 2025
- Updated appVersion to 2.5.4 [Diana Boiangiu - [`261dc5e2`](https://github.com/eea/helm-charts/commit/261dc5e24a14c6ec78ec440e3a034e742046d695)]

### Version 0.1.15 - 15 October 2025
- Updated appVersion to 2.5.3 [Diana Boiangiu - [`77513423`](https://github.com/eea/helm-charts/commit/77513423d0b3c60d1d6a8bdce593602550c784c5)]

### Version 0.1.14 - 28 April 2025
- Updated appVersion to 2.5.2 [Diana Boiangiu - [`df49391`](https://github.com/eea/helm-charts/commit/df493911e97c378e0683e57f9cedc28a78300c94)]

### Version 0.1.13 - 15 April 2025
- Updated appVersion to 2.5.1 [Diana Boiangiu - [`22b5ac8`](https://github.com/eea/helm-charts/commit/22b5ac89ca2180722ab177ebd60093ee74133aa9)]

### Version 0.1.12
- Updated appVersion to 2.5.0.

### Version 0.1.11
- Updated appVersion to 2.4.6.

### Version 0.1.10
- Updated appVersion to 2.4.5.

### Version 0.1.9
- Updated appVersion to 2.4.4.

### Version 0.1.8
- Updated appVersion to 2.4.3.

### Version 0.1.7
- Updated appVersion to 2.4.2.

### Version 0.1.6
- Updated appVersion to 2.4.1.

### Version 0.1.5
- Added network policy support.

### Version 0.1.4
- Updated appVersion to 2.4.0.

### Version 0.1.3
- Disabled liveness and readiness probes when debugTail is enabled.

### Version 0.1.2
- Fixed debugTail default flag.

### Version 0.1.1
- Added debugTail flag.

### Version 0.1.0
- Initial release.
