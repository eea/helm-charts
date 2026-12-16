# Reportnet Varnish

Varnish for Reportek.

[See more](https://github.com/eea/eea.docker.varnish-reportek)

## Configuration

- `timezone` - Time zone.
- `varnishHTTPPort` - Port Varnish listens on (container, Service target and policy port). Default 8080; keep it at 1024 or above with the default non-root `securityContext`.
- `varnishHTTPSPort` - Port for HTTPS traffic.
- `varnishSize` - Size of the varnish cache.
- `varnishCFGContent` - Content of the configuration file.
- `varnishBackend` - Backend to use.
- `varnishBackendPort` - Port of the backend.
- `varnishDNSTTL` - TTL for DNS.
- `varnishBERESPTTL` - TTL for BERESP.
- `varnishStaticTTL` - TTL for STATIC. Default 6h.
- `varnishBERESPGrace` - Grace period for BERESP.
- `varnishBERESPKeep` - Keep period for BERESP.
- `workdirTmpfs.enabled` / `workdirTmpfs.sizeLimit` - Put varnishd's working directory (`/var/lib/varnish`: shared-memory log, compiled VCL) on a memory-backed emptyDir, as upstream recommends; when disabled it is a disk emptyDir (the root filesystem is read-only). Defaults to true / 256Mi. Uses ~82 MB at the default log size, counted toward the memory limit.
- `networkPolicy.enabled` - Enable network policy. Defaults to false.
- `networkPolicy.ingressFrom` - Peers allowed in on the Varnish port: the ingress controllers and Gateway API implementations. Defaults to [] (no one): the parent chart sets it.
- `networkPolicy.allowedComponents` - Components (`app.kubernetes.io/component`) of the pods of the same release allowed in on the Varnish port, to PURGE the cache. Defaults to [] (no one): the parent chart sets it.
- `networkPolicy.additionalIngress` - Additional ingress rules to be added to the default ones. Defaults to [].
- `networkPolicy.additionalEgress` - Additional egress rules to be added to the default ones. Defaults to [].
- `networkPolicy.spec` - Other NetworkPolicy spec keys; `podSelector`, `policyTypes`, `ingress` and `egress` are rejected (use the `additional*` lists). Defaults to {}.
- `networkPolicy.backendSelectorLabels` - Labels to select the backend pods.
- `podSecurityContext` / `securityContext` - Default: RuntimeDefault seccomp; non-root 1000:1000 (the image's `varnish` user), no privilege escalation, all capabilities dropped, read-only root filesystem (an init container copies `/etc/varnish` to an emptyDir). The image itself is `USER root`; as non-root, varnishd runs without its jail.

Default network policy includes:
- Ingress:
  - Allow access on the Varnish port (`varnishHTTPPort`) only from `networkPolicy.ingressFrom` (the ingress controllers) and the `networkPolicy.allowedComponents` pods of the release.
- Egress:
  - Allow DNS resolution (port 53) to any pod in the kube-system namespace, whatever the labels of the DNS pods
  - Allow access to the backend pods. These need to be defined in the backendSelectorLabels.

Example using additionalIngress/Egress (adds to defaults):
```yaml
networkPolicy:
  additionalIngress:
    - from:
        - podSelector:
            matchLabels:
              app: frontend
  additionalEgress:
    - to:
        - podSelector:
            matchLabels:
              app: backend
```

Example in parent chart's `values.yaml`:

Assuming your parent chart defines a backend service whose pods have the labels `app: my-backend-app` and `component: backend`, you would configure your parent chart's `values.yaml` like this:

```yaml
rn-varnish: # Assuming you named your rn-varnish subchart "rn-varnish"
  networkPolicy:
    enabled: true
    backendSelectorLabels:
      app: my-backend-app
      component: backend
  varnishBackend: my-backend-service # Name of your backend service in the parent chart
  varnishBackendPort: 8080
```

## Releases

### Version 0.10.4 - 16 December 2026
- global.clusterDnsPodSelector: optional pod selector for the DNS egress rule (default unchanged: any pod of kube-system) [Olimpiu Rob - [`04e0e03a0`](https://github.com/eea/helm-charts/commit/04e0e03a0d16958f680882fc9be827942658b834)]

### Version 0.10.3 - 11 December 2026
- Comments: varnishCFGContent works as non-root, the backend port in the policy must equal the container port [Olimpiu Rob - [`b57592fb6`](https://github.com/eea/helm-charts/commit/b57592fb6d63af8a02d8c25ae3114f7f23051840)]

### Version 0.10.2 - 10 December 2026
- Read-only root filesystem (VCL copied to an emptyDir by an init container), runAsNonRoot on the pod, ingress only from the ingressFrom peers and allowedComponents set by the parent (none by default), DNS to any kube-system pod, harden the test pod [Olimpiu Rob - [`ba801ba44`](https://github.com/eea/helm-charts/commit/ba801ba445f8fb3b3392866cbac7623f31f8510d)]

### Version 0.10.1 - 03 December 2026
- Run as non-root with all capabilities dropped, tmpfs workdir, fix VARNISH_BERESP_KEEP, quote env values, port and policy fixes, pin helm test [Olimpiu Rob - [`afbae8a1e`](https://github.com/eea/helm-charts/commit/afbae8a1effe92d44099008d2c80954f1150076a)]

### Version 0.10.0 - 16 November 2026
- Automated release of [eeacms/reportek-varnish:9.1-1.2](https://github.com/eea/eea.docker.varnish-reportek/releases) [EEA Jenkins - [`75a7b518c`](https://github.com/eea/helm-charts/commit/75a7b518ca82b62aa2c053a7c5045401ed231be4)]

### Version 0.9.0 - 12 November 2026
- Automated release of [eeacms/reportek-varnish:9.1-1.1](https://github.com/eea/eea.docker.varnish-reportek/releases) [EEA Jenkins - [`7ffc39410`](https://github.com/eea/helm-charts/commit/7ffc39410735cb2bd02ccdbe32f948e9563615a4)]

### Version 0.8.0 - 11 November 2026
- Automated release of [eeacms/reportek-varnish:9.1-1.0](https://github.com/eea/eea.docker.varnish-reportek/releases) [EEA Jenkins - [`179f8d1fe`](https://github.com/eea/helm-charts/commit/179f8d1fe8a6c6fc94161f2b4add8aca00e43594)]

### Version 0.7.0 - 10 November 2026
- Automated release of [eeacms/reportek-varnish:8.0-1.2](https://github.com/eea/eea.docker.varnish-reportek/releases) [EEA Jenkins - [`9a30c47cb`](https://github.com/eea/helm-charts/commit/9a30c47cb26895e97ae42bd72bfb5672e45e7229)]

### Version 0.6.2 - 08 July 2026
- Allow ingress to varnish port from anywhere in network policy [Olimpiu Rob - [`b4d3160e`](https://github.com/eea/helm-charts/commit/b4d3160e8cc97be7b731ac3510dac8c189981b2f)]

### Version 0.6.1 - 06 July 2026
- Added varnishStaticTTL env [Olimpiu Rob - [`0d057e1f`](https://github.com/eea/helm-charts/commit/0d057e1fe4970ba3e099d9e8c2db04641066d29b)]

### Version 0.6.0 - 06 July 2026
- Automated release of [eeacms/reportek-varnish:8.0-1.1](https://github.com/eea/eea.docker.varnish-reportek/releases) [EEA Jenkins - [`85206d91`](https://github.com/eea/helm-charts/commit/85206d91a89be654e581108b9ac22be33f880a94)]

### Version 0.5.0 - 03 October 2025
- Automated release of [eeacms/reportek-varnish:7.7-1.2](https://github.com/eea/eea.docker.varnish-reportek/releases) [EEA Jenkins - [`1b77220e`](https://github.com/eea/helm-charts/commit/1b77220eee42084348bf106a267e2e4d9eef995f)]

### Version 0.4.0 - 01 September 2025
- Automated release of [eeacms/reportek-varnish:7.7-1.1](https://github.com/eea/eea.docker.varnish-reportek/releases) [EEA Jenkins - [`09553f75`](https://github.com/eea/helm-charts/commit/09553f75cf5a54e93b74ccac3d03d6f33704fbcd)]

### Version 0.3.0 - 21 May 2025
- Automated release of [eeacms/reportek-varnish:7.7-1.0](https://github.com/eea/eea.docker.varnish-reportek/releases) [EEA Jenkins - [`a751543`](https://github.com/eea/helm-charts/commit/a75154391e2ff9f874c1b62af800441cd0b7bb9d)]

### Version 0.2.0 - 14 March 2025
- Automated release of [eeacms/reportek-varnish:7.6-1.0](https://github.com/eea/eea.docker.varnish-reportek/releases) [EEA Jenkins - [`4df4331`](https://github.com/eea/helm-charts/commit/4df433174ed03a473195b47e34a19d3c178b775e)]

### Version 0.1.10
- Fixed nintend for backendSelectorLabels in networkpolicy template.

### Version 0.1.9
- Set networkPolicy enabled to false by default.
- Added backendSelectorLabels to select the backend pods.

### Version 0.1.8
- Renamed network policy metadata component label to network-policy.

### Version 0.1.7
- Added additional ingress/egress rules support

### Version 0.1.6
- Added NetworkPolicy support

### Version 0.1.5
- Updated appVersion to 7.5-1.0

### Version 0.1.4
- Some refactoring and added component labels

### Version 0.1.3
- Removed autoKillCron variable since, using it, causes varnish to no longer respond

### Version 0.1.2
- Changed default port to 8080

### Version 0.1.1
- Added enabled flag

### Version 0.1.0
- Initial release
