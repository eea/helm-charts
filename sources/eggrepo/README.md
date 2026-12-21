EEA Eggrepo
===========

For deployment into production set:

    ingress:
      enabled: true

Uploads require an Eionet LDAP login. To allow only some users, set
`ldapAllowedUsers` to their uids separated by space (e.g. `user1 user2`);
leave it empty to allow any LDAP user.

## Gotchas

- `/simple/` is one flat page with every file of every package, rendered on
  each request. The backend (werkzeug 0.4, python2) is single-threaded with a
  tiny listen backlog, so it refuses connections under load. Threads don't help
  (the render is CPU bound and python2 has the GIL); the chart runs it forking
  instead (`cluerelmgr-server --processes`, image 2.4+), see
  `eggrepo.processes`.
- mod_cache_disk does not create `CacheRoot`; if it is missing nothing is
  stored and every response is `X-Cache: MISS` (only `cache:debug` logs show
  `store_body failed`). It is the `httpd-cache` emptyDir mount.
- mod_cache_disk skips responses over 1MB by default, and `/simple/` is bigger,
  hence `httpd.cache.maxFileSize`.
- Helm renders numbers of 1000000 and above as `1.048576e+08`, which Apache
  reads as `1`. Use `| int64` for such values in the config templates.
- `CacheLock` only serves stale copies of an existing entry; with an empty
  cache every concurrent request goes to the backend. The httpd startupProbe
  requests `/simple/` so a new pod gets traffic only with a warm cache.
- Probes must not hit backend pages: on a busy backend they time out and pods
  drop out of the service. httpd uses `/healthz` (served by apache itself), the
  backend uses `/favicon.ico`.

## Releases

### Version 0.7.0 - 21 December 2026
- Upgrade to version 3.4, fixing the http url on eggs bug [valentinab25 - [`1a4a7466f`](https://github.com/eea/helm-charts/commit/1a4a7466fadefc35e72613fbd8166eaac449a40b)]

### Version 0.6.0 - 17 December 2026
- Add restiction on user names who can do POST [valentinab25 - [`47cb683a6`](https://github.com/eea/helm-charts/commit/47cb683a6dcceae855d8f8f25b4101ff87fd52f9)]

### Version 0.5.2 - 17 December 2026
- Automated release of [eeacms/apache:2.4-3.6](https://github.com/eea/eea.docker.apache/releases) [EEA Jenkins - [`a527fbeed`](https://github.com/eea/helm-charts/commit/a527fbeed30423ea2438d1b5e47c2627e4ac40f9)]

### Version 0.5.1 - 27 October 2026
- Fix default values for performance [valentinab25 - [`e7c2cd425`](https://github.com/eea/helm-charts/commit/e7c2cd4250f75132ffbb82c2f2644664e71d4f27)]

### Version 0.5.0 - 27 October 2026
- Upgrade apache, add cache, improve performance, mount static files in apache [valentinab25 - [`3f6f0251d`](https://github.com/eea/helm-charts/commit/3f6f0251d4c19472ed8845ef3c0a80723ee3ff02)]

### Version 0.4.6 - 12 May 2025
- Add trailing slash to /simple [valentinab25 - [`ffaacf3`](https://github.com/eea/helm-charts/commit/ffaacf3574f23bec0c0fc3238efb4afbfffd2d09)]

### Version 0.4.5 - 12 May 2025
- Add redirect to from /d/REPO to /d/REPO/ [valentinab25 - [`aba1966`](https://github.com/eea/helm-charts/commit/aba1966178992e6d3cf4af9871f2f0faccbafa64)]

### Version 0.4.4 - 12 May 2025
- Added new ingress configuration vars [valentinab25 - [`7105349`](https://github.com/eea/helm-charts/commit/710534985707f26efb855caf5f1e1133e84ac60e)]

### Version 0.4.3 - 08 May 2025
- Fix statefulset servicename [valentinab25 - [`8a8ff1b`](https://github.com/eea/helm-charts/commit/8a8ff1b6444ea7fa7deff634b1af57de5390ae3d)]

### Version 0.4.2 - 07 May 2025
- Refactor values, names, questions [valentinab25 - [`dc81826`](https://github.com/eea/helm-charts/commit/dc81826950d54d1787932274301be18e308e691d)]

### Version 0.4.1 - 07 May 2025
- Rename services, refactor headers [valentinab25 - [`dda5609`](https://github.com/eea/helm-charts/commit/dda56092bd07419835391f4246c0db3215e8008c)]

### Version 0.4.0 - 26 March 2025
- fix apache configuration, refactor [valentinab25 - [`188ca9f`](https://github.com/eea/helm-charts/commit/188ca9f51e8cf402d6b68f1c450bc4b164185fd6)]

### Version 0.2.1
- 0.2.1 Fix problem where X-Forwarded-Host has two values because there are two reverse proxies in front of it.


### Version 0.2.0
- Use ProxyPreserveHost instead of ProxyPassReverse

### Version 0.1.0
-  Direct migration from docker-compose.yml

