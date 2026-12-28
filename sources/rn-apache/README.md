# Reportnet BDR Apache

BDR Apache Chart for BDR

## Configuration

- `serverName` / `serverAdmin` - Used in the vhost and its rewrites.
- `zopeBackend` - Zope service the catch-all rule proxies to (port 8080).
- `bdrRegistryUrl` / `bdrRegistryNotificationsUrl` - Targets for `/registry` and `/notifications`, e.g. `http://<service>:<port>`. A trailing `/` is ignored; the rules only forward paths that are empty or start with `/`.
- `defaultWebformsUrl`, `webforms` - Webforms targets.
- `registriesHealthChecks` - Exact paths (`/<name>` or `/<name>/`) proxied to fixed URLs.
- `mailtrap.enabled` / `mailtrap.path` / `mailtrap.service` - Optional `/<path>` proxy to an in-cluster mail catcher.
- `livenessProbe` - TCP check on the HTTP port by default, so Apache is not restarted when Zope is slow or down (an HTTP check on `/` is proxied to Zope). `readinessProbe` stays an HTTP check on `/`.
- `securityHeaders` - Apache's own security headers (Content-Security-Policy, with `report-uri` from `sentryReportUri` when set, X-Content-Type-Options, Referrer-Policy, X-Frame-Options, X-Xss-Protection, Strict-Transport-Security, Server). Defaults to true; set it to false when the ingress in front sets them, else browsers enforce both Content-Security-Policies. Feature-Policy and Expect-CT, which browsers no longer use, are no longer sent.
- `accessLog` - Access log target. Defaults to `/proc/self/fd/1` (stdout).
- `podSecurityContext` / `securityContext` - The image's entrypoint and the httpd master start as root (they write the vhost, chown `logs/`, bind 80/443) and run the workers as `www-data`. The default keeps only NET_BIND_SERVICE, SETUID, SETGID, CHOWN and DAC_OVERRIDE, with RuntimeDefault seccomp and no privilege escalation.

The vhost is passed as an env var and read only at start; a checksum annotation rolls the pods when it changes.

Network Policy:
- `networkPolicy.enabled` - Enable network policy. Defaults to false. Ingress on 80 only from `networkPolicy.ingressFrom`; egress to DNS (any pod of kube-system, or `global.clusterDnsPodSelector`), Zope, the registries and, with `networkPolicy.httpsEgress` (default), HTTPS outside `networkPolicy.clusterCidrs`.
- `global.clusterDnsPodSelector` - Pod selector narrowing the DNS egress rule from any pod of kube-system to the DNS pods (ex: `{matchExpressions: [{key: k8s-app, operator: In, values: [kube-dns, coredns]}]}`), read from the parent chart's global values. Defaults to empty (any pod of kube-system). Set it only where it was checked on the cluster: a selector that matches no pod blocks name resolution.
- `networkPolicy.ingressFrom` - Peers allowed in on port 80: the ingress controllers and Gateway API implementations (NetworkPolicy peers, ex: a namespaceSelector for their namespace). Defaults to [] (no one): the parent chart sets it.
- `networkPolicy.httpsEgress` - HTTPS (443) to anywhere outside `networkPolicy.clusterCidrs`. Defaults to true; set it to false when the parent chart allows the exact destinations itself.
- `networkPolicy.clusterCidrs` - Address ranges excluded from the HTTPS egress rule and from every `0.0.0.0/0` ipBlock in `additionalEgress`: the cluster's pod and service networks and link-local addresses. Defaults to 10.42.0.0/16, 10.43.0.0/16, 169.254.0.0/16 (RKE2). `global.clusterCidrs`, when the parent chart sets it, takes precedence.
- `networkPolicy.additionalIngress` - Additional ingress rules to be added to the default ones. Defaults to [].
- `networkPolicy.additionalEgress` - Additional egress rules to be added to the default ones. Defaults to [].
- `networkPolicy.spec` - Other NetworkPolicy spec keys; `podSelector`, `policyTypes`, `ingress` and `egress` are rejected (use the `additional*` lists). Defaults to {}.

## Releases

### Version 0.4.3 - 28 December 2026
- rn-apache: send X-Forwarded-Scheme https to the BDR registries [Olimpiu Rob - [`6db1f318f`](https://github.com/eea/helm-charts/commit/6db1f318f740e56e965ca958d35f05918671caa0)]

### Version 0.4.2 - 16 December 2026
- Added securityHeaders true/false, default true [Olimpiu Rob - [`56d5c59a0`](https://github.com/eea/helm-charts/commit/56d5c59a0377cc6891e26a3035d01741967e75ba)]

### Version 0.4.1 - 16 December 2026
- global.clusterDnsPodSelector: optional pod selector for the DNS egress rule (default unchanged: any pod of kube-system) [Olimpiu Rob - [`c80320deb`](https://github.com/eea/helm-charts/commit/c80320debe7c333ffff577073397161e066f2844)]

### Version 0.4.0 - 14 December 2026
- networkPolicy.httpsEgress, to drop the HTTPS-to-anywhere rule [Olimpiu Rob - [`6bc53e288`](https://github.com/eea/helm-charts/commit/6bc53e2881736870287c1ce51ef42cee94206403)]

### Version 0.3.4 - 11 December 2026
- Read global.clusterCidrs (else networkPolicy.clusterCidrs) and also exclude it from every 0.0.0.0/0 ipBlock in additionalEgress [Olimpiu Rob - [`b9bf58ba8`](https://github.com/eea/helm-charts/commit/b9bf58ba8033106c2175d4abbf7e6bbd1986b91c)]

### Version 0.3.3 - 10 December 2026
- Ingress only from the ingressFrom peers set by the parent (none by default), HTTPS egress excludes the cluster ranges, DNS to any kube-system pod, harden the test pod [Olimpiu Rob - [`c94280126`](https://github.com/eea/helm-charts/commit/c94280126f669dd4e0e1593e9f1004eaa59f4e11)]

### Version 0.3.2 - 03 December 2026
- Tighten proxy rewrite patterns, minimal capabilities, TCP liveness, access log to stdout, roll pods on config change, policy guard, pinned helm test [Olimpiu Rob - [`a18d16a1e`](https://github.com/eea/helm-charts/commit/a18d16a1e12cf413d4f3efe9cbb4cf565132079d)]

### Version 0.3.1 - 02 December 2026
- Allow ingress on http from any source in networkpolicy [Olimpiu Rob - [`ab8c749b3`](https://github.com/eea/helm-charts/commit/ab8c749b3fbde0ac01b8829de4f1a15f17b1fda3)]

### Version 0.3.0 - 27 October 2026
- Automated release of [eeacms/apache:2.4-3.5](https://github.com/eea/eea.docker.apache/releases) [EEA Jenkins - [`d8013acc3`](https://github.com/eea/helm-charts/commit/d8013acc3b7081ad21c72fae4a389c099a2f7527)]

### Version 0.2.0 - 13 March 2025
- Automated release of [eeacms/apache:2.4-3.4](https://github.com/eea/eea.docker.apache/releases) [EEA Jenkins - [`418c9ac`](https://github.com/eea/helm-charts/commit/418c9ac646b7ba0462fe828081653286d7b1dfce)]

### Version 0.1.8
- Added default timezone configuration.

### Version 0.1.7
- Updated to Apache 2.4-3.4-alpine.
- Added network policy configuration.

### Version 0.1.6
  - Added registries health checks

### Version 0.1.5
  - Added matomo in script-src CSP

### Version 0.1.4
  - Further tweaks to the mailtrap rewrite rule

### Version 0.1.3
  - Tweaked the mailtrap rewrite rule

### Version 0.1.2
  - Renamed mailtrap host to service so that it's clearer that it requires the service name

### Version 0.1.1
  - Added mailtrap configuration

### Version 0.1.0
  - Initial release.
