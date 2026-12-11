## Releases

### Version 0.2.4 - 10 December 2026
- Read-only root filesystem for nlp-searchlib (writable /app/var log + /tmp emptyDir, PYTHONDONTWRITEBYTECODE, no SA token); tika, rsync and scrubber-app unchanged. Refs [#311286](https://taskman.eionet.europa.eu/issues/311286) [Silviu - [`43b6adc8c`](https://github.com/eea/helm-charts/commit/43b6adc8cc0f317731d25557e23e4fb826362465)]

### Version 0.2.1 - 09 December 2026
- Sync scrubber with 01prod gem-baked image, add NetworkPolicies and container hardening, apply custom scrub keys from scrub_keys.json (scrubber image v0.0.2). Refs [#311198](https://taskman.eionet.europa.eu/issues/311198) [Silviu - [`64cdbe768`](https://github.com/eea/helm-charts/commit/64cdbe7686df3d724e56d64a334beddc2ba4a562)]

