# Matomo Helm Chart

## What is Matomo?
Matomo is a free and open source web analytics application written by a team of international developers that runs on a PHP/MySQL webserver. It tracks online visits to one or more websites and displays reports on these visits for analysis. As of September 2015, Matomo was used by nearly 900 thousand websites, or 1.3% of all websites, and has been translated to more than 45 languages. New versions are regularly released every few weeks.

You can learn more about Matomo at [https://www.matomo.org/](https://www.matomo.org/).

This Helm chart deploys Matomo, the open-source web analytics platform, on Kubernetes.

## Prerequisites

* Kubernetes 1.19+
* Helm 3.2.0+
* A Persistent Volume (PV) provisioner in your Kubernetes cluster if you intend to use persistent storage (recommended for production).

## Installing the Chart

To install the chart with the release name `my-matomo-release` in the `matomo-namespace`:

```bash
helm repo add eea https://artifactory.eea.europa.eu/artifactory/helm-charts
helm install my-matomo-release eea/matomo --namespace matomo-namespace --create-namespace
```

## Uninstalling the Chart

To uninstall the `my-matomo-release`:

```bash
helm uninstall my-matomo-release --namespace matomo-namespace
```

## Upgrading the Chart

To upgrade an existing release named `my-matomo-release` in the `matomo-namespace` to a new version of the chart, you can use the `helm upgrade` command:

```bash
helm upgrade my-matomo-release eea/matomo --namespace matomo-namespace
```

It's recommended to check the release notes for any breaking changes or specific upgrade instructions before upgrading. You may also want to back up your Matomo instance (database and persistent volume data) before performing an upgrade.

## Public / internal access split

With `ingress.split.enabled: true` the chart creates two Ingresses for the same
hostname:

| Ingress | Paths | Access |
|---------|-------|--------|
| `<release>-ingress-public` | `ingress.split.publicPaths`: `/matomo.php`, `/piwik.php`, `/matomo.js`, `/piwik.js`, `/js/` (compressed tracker, Tag Manager containers), `/plugins/HeatmapSessionRecording/configs.php` | Internet |
| `<release>-ingress` | `/` (UI, API, reports, everything else) | Only `ingress.split.internalSourceRanges` |

ingress-nginx merges both into one server block. The public paths are Exact or
Prefix matches, more specific than `/`, so tracking requests take the public
route. No regex paths are used. Only the internal Ingress carries the
cert-manager annotation; both use the same TLS secret.

Things that stop working from outside the internal network:

- the opt-out iframe/JS (`index.php?module=CoreAdminHome&action=optOut...`) if
  a public site embeds it;
- embedded widgets (`module=Widgetize`) and API calls from outside;
- log import or other jobs that call the API from outside the internal ranges.

Add paths to `ingress.split.publicPaths` if any of these are needed.

`ingress.split.restrictPodAccess: true` also limits the Matomo pod's HTTP port
to the ingress controller (`ingress.split.ingressControllerSelector`, default
namespace `kube-system`) and pods in this namespace. Without it, any pod in the
cluster can reach the UI directly.

Verify after enabling, from a machine **outside** the internal ranges:

    curl -s -o /dev/null -w '%{http_code}\n' https://<host>/                # 403
    curl -s -o /dev/null -w '%{http_code}\n' https://<host>/matomo.js       # 200
    curl -s -o /dev/null -w '%{http_code}\n' https://<host>/matomo.php      # 200
    curl -s -o /dev/null -w '%{http_code}\n' -H 'X-Forwarded-For: <an internal IP>' https://<host>/   # must stay 403

A 200 on `/` means the controller does not see the real client IP; a 200 on
the last line means it trusts a spoofable `X-Forwarded-For`.

## Read-only root filesystem

`readOnlyRootFilesystem: true` (default) mounts the root filesystem of every
container read-only, except the postfix subchart (its entrypoint generates
`/etc/postfix/main.cf` and the mail queue lives in `/var/spool/postfix`).
Paths the applications write to are `emptyDir` volumes:

| Container | Writable paths |
|-----------|----------------|
| matomo (php-fpm) | `/var/www/html` (code copy, already an emptyDir), `/tmp`; config, plugins and misc are on PVCs |
| nginx | `/var/cache/nginx`, `/run` |
| archive, delete-data, ldapsync jobs | `/var/www/html` (`run_env_prepare.sh` copies the code, `/config` and `/plugins` here), `/tmp` |
| mariadb | `/run/mysqld`, `/tmp` (temporary tables) |
| geoipupdate | `/tmp`, `/var/lib/geoipupdate` |
| init containers | none |

The emptyDir volumes use node disk, as the container layer did before.
If a container fails with `Read-only file system`, add an emptyDir for that
path or set `readOnlyRootFilesystem: false`.

After the first upgrade, check:

```sh
kubectl -n <ns> logs deploy/<release>-matomo -c matomo
kubectl -n <ns> logs deploy/<release>-matomo -c nginx
kubectl -n <ns> create job --from=cronjob/<release>-archive-0 ro-test-archive
kubectl -n <ns> create job --from=cronjob/<release>-geoipupdate ro-test-geoip
kubectl -n <ns> logs job/ro-test-archive -c matomocron-archive-0
kubectl -n <ns> logs job/ro-test-geoip
```

## Container hardening and outbound traffic

### Pods and containers

- **Service-account token:** no pod mounts one (`automountServiceAccountToken: false`).
  No Matomo workload calls the Kubernetes API.
- **`containerSecurity.enabled: true`** (default) sets, on every Matomo
  container: `allowPrivilegeEscalation: false`, the `RuntimeDefault` seccomp
  profile (pod level), and `capabilities.drop: [ALL]` with only the
  capabilities listed in `containerSecurity.capabilities.<container>` added
  back. The images still start as root, so they keep the root capabilities
  they use (chown of the code copy, switching to the worker user, binding
  port 80). If a container fails with `Operation not permitted`, add the
  missing capability to its list.
- The postfix subchart has its own hardening (`postfix.securityContext`).
- Running as non-root is not implemented yet.

### Outbound traffic (egress)

With `securityEnabled` and `egress.enabled` (both default `true`), each
component gets a NetworkPolicy that denies all outbound traffic except:

| Component | DNS | mariadb:3306 | postfix:25 | matomo pod | HTTPS to public addresses |
|-----------|-----|--------------|------------|------------|---------------------------|
| matomo (web) | yes | yes | yes | – | if `egress.matomoInternet` |
| archive jobs | yes | yes | yes (scheduled reports) | yes | if `egress.matomoInternet` |
| delete-data job | yes | yes | – | yes | – |
| ldapsync job | yes | yes | – | – | yes (Entra ID, Microsoft Graph) |
| geoipupdate job | yes | – | – | – | yes (MaxMind) |
| mariadb | no egress at all | | | | |
| postfix | subchart: DNS and the relay port | | | | |

"Public addresses" is `egress.internet.cidr` minus `egress.internet.except`
(private ranges and link-local, including cloud metadata), on
`egress.internet.ports` (443). If outbound traffic must go through an HTTP
proxy or another internal service, add rules under `egress.extra.<component>`.

`egress.matomoInternet` covers Matomo's update check, Marketplace and feeds.
To turn it off, first disable these features in `config/config.ini.php`:

```ini
[General]
enable_internet_features = 0
```

After enabling, check on dev:

```sh
kubectl -n <ns> create job --from=cronjob/<release>-ldapsync egress-test-ldap
kubectl -n <ns> create job --from=cronjob/<release>-geoipupdate egress-test-geoip
kubectl -n <ns> create job --from=cronjob/<release>-archive-0 egress-test-archive
kubectl -n <ns> logs job/egress-test-ldap -c matomocron-ldapsync
```

The ldapsync job always reports success (`|| true`), so read its log.

## Configurable Parameters

The following table lists the configurable parameters of the Matomo chart and their default values.

| Parameter                                              | Description                                                                                                                                | Default Value                                                                                                                                                  |
|--------------------------------------------------------|--------------------------------------------------------------------------------------------------------------------------------------------|----------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `timezone`                                             | Time zone for the deployment (e.g. Europe/Copenhagen).                                                                                     | `Europe/Copenhagen`                                                                                                                                            |
| `pvc.resourcePolicyKeep`                               | If `true`, PersistentVolumeClaims are retained when the Helm release is deleted.                                                           | `true`                                                                                                                                                         |
| `matomo.hostname`                                      | The primary public hostname for accessing your Matomo instance.                                                                            | `matomo.eea.europa.eu`                                                                                                                                         |
| `matomo.image.repository`                              | Image repository for Matomo application.                                                                                                   | `eeacms/matomo`                                                                                                                                                |
| `matomo.image.tag`                                     | Image tag for Matomo application.                                                                                                          | `5.3.2-1`                                                                                                                                                      |
| `matomo.replicaCount`                                  | Number of Matomo application replicas (containers).                                                                                        | `1`                                                                                                                                                            |
| `matomo.username`                                      | Optional username for the Matomo default user. If not set, a default username 'user' will be used.                                         | `""`                                                                                                                                                           |
| `matomo.password`                                      | Optional password for the Matomo default user. If set, it overrides the default password. Ensure this is a strong, unique password if set. | `""`                                                                                                                                                           |
| `matomo.token`                                         | Matomo API authentication token for a user with permissions to import logs. Found in Matomo Admin > Personal > API Authentication Token.   | `REPLACEME`                                                                                                                                                    |
| `matomo.storage`                                       | Size of the persistent volume for Matomo data (e.g., 10Gi).                                                                                | `10Gi`                                                                                                                                                         |
| `matomo.storageClassName`                              | StorageClass for Matomo persistent volume. Leave empty for default.                                                                        | `""`                                                                                                                                                           |
| `matomo.environment.PHP_MEMORY_LIMIT`                  | PHP memory limit for Matomo website containers (e.g., 4096Mi). At least 4096Mi.                                                            | `4096Mi`                                                                                                                                                       |
| `matomo.environment.PHP_MAX_EXECUTION_TIME`            | PHP maximum execution time for Matomo website.                                                                                             | `"0"`                                                                                                                                                          |
| `matomo.environment.PHP_MAX_INPUT_TIME`                | PHP maximum input time for Matomo website.                                                                                                 | `"0"`                                                                                                                                                          |
| `matomo.environment.NGINX_HTTP_PORT_NUMBER`            | Nginx HTTP port number for Matomo website.                                                                                                 | `"9080"`                                                                                                                                                       |
| `matomo.resources.requests.memory`                     | Matomo website memory requests (e.g., 2Gi). At least 2Gi.                                                                                  | `2Gi`                                                                                                                                                          |
| `matomo.resources.limits.memory`                       | Matomo website memory limit (e.g., 5Gi). Must be more than the PHP memory_limit.                                                           | `5Gi`                                                                                                                                                          |
| `mariadb.image.repository`                             | Image repository for MariaDB.                                                                                                              | `mariadb`                                                                                                                                                      |
| `mariadb.image.tag`                                    | Image tag for MariaDB.                                                                                                                     | `10.11.11`                                                                                                                                                     |
| `mariadb.user`                                         | Username for Matomo to connect to MariaDB.                                                                                                 | `eea_matomo`                                                                                                                                                   |
| `mariadb.database`                                     | Database name for Matomo within MariaDB.                                                                                                   | `eea_matomo_db`                                                                                                                                                |
| `mariadb.password`                                     | Password for the MariaDB user specified in `mariadb.user`.                                                                                 | `REPLACEME`                                                                                                                                                    |
| `mariadb.rootPassword`                                 | Password for the MariaDB root user.                                                                                                        | `REPLACEME`                                                                                                                                                    |
| `mariadb.environment.MYSQL_ALLOW_EMPTY_PASSWORD`       | Set to `"yes"` to allow MariaDB to run with an empty root password. **Not recommended for production.**                                    | `"no"`                                                                                                                                                         |
| `mariadb.storage`                                      | Storage size for MariaDB persistent volume (e.g., 10Gi).                                                                                   | `10Gi`                                                                                                                                                         |
| `mariadb.storageClassName`                             | StorageClass for MariaDB persistent volume. Leave empty for default.                                                                       | `""`                                                                                                                                                           |
| `mariadb.resources.requests.memory`                    | MariaDB memory requests (e.g., 7Gi). At least 7Gi.                                                                                         | `7Gi`                                                                                                                                                          |
| `mariadb.resources.limits.memory`                      | MariaDB memory limit (e.g., 10Gi).                                                                                                         | `10Gi`                                                                                                                                                         |
| `mariadb.commands`                                     | MariaDB server startup commands.                                                                                                           | See `values.yaml`                                                                                                                                              |
| `geoipupdate.image.repository`                         | Image repository for GeoIP update.                                                                                                         | `maxmindinc/geoipupdate`                                                                                                                                       |
| `geoipupdate.image.tag`                                | Image tag for GeoIP update.                                                                                                                | `v7.1`                                                                                                                                                         |
| `geoipupdate.accountId`                                | Maxmind GeoIP account ID. Used for updating GeoIP database.                                                                                | `REPLACEME`                                                                                                                                                    |
| `geoipupdate.licenseKey`                               | Maxmind license key. Used for updating GeoIP database.                                                                                     | `REPLACEME`                                                                                                                                                    |
| `geoipupdate.cronSchedule`                             | Cron schedule for updating GeoIP database.                                                                                                 | `"0 4 5 * *"`                                                                                                                                                  |
| `geoipupdate.environment.GEOIPUPDATE_EDITION_IDS`      | Which GeoIP databases to download (e.g., GeoLite2-City).                                                                                   | `GeoLite2-City`                                                                                                                                                |
| `geoipupdate.environment.GEOIPUPDATE_VERBOSE`          | Enable verbose output for GeoIP update process (e.g., 1 for true, 0 for false).                                                            | `1`                                                                                                                                                            |
| `geoipupdate.resources.requests.memory`                | Memory requests for GeoIP update container.                                                                                                | `NODATA`                                                                                                                                                       |
| `geoipupdate.resources.limits.memory`                  | Memory limits for GeoIP update container.                                                                                                  | `NODATA`                                                                                                                                                       |
| `postfix.image.repository`                             | Image repository for Postfix.                                                                                                              | `eeacms/postfix`                                                                                                                                               |
| `postfix.image.tag`                                    | Image tag for Postfix.                                                                                                                     | `3.5-1.0`                                                                                                                                                      |
| `postfix.user`                                         | User for Postfix.                                                                                                                          | `postfix`                                                                                                                                                      |
| `postfix.password`                                     | Password for Postfix user.                                                                                                                 | `REPLACEME`                                                                                                                                                    |
| `postfix.relay`                                        | Relay host for Postfix to send emails.                                                                                                     | `ironports.eea.europa.eu`                                                                                                                                      |
| `postfix.port`                                         | Port for Postfix relay.                                                                                                                    | `8587`                                                                                                                                                         |
| `postfix.environment.TZ`                               | Timezone for Postfix container.                                                                                                            | `Europe/Copenhagen`                                                                                                                                            |
| `postfix.resources.requests.memory`                    | Postfix memory requests.                                                                                                                   | `256Mi`                                                                                                                                                        |
| `postfix.resources.limits.memory`                      | Postfix memory limits.                                                                                                                     | `256Mi`                                                                                                                                                        |
| `matomocronArchive.image.repository`                   | Image repository for Matomo archive cronjob.                                                                                               | `eeacms/matomo`                                                                                                                                                |
| `matomocronArchive.image.tag`                          | Image tag for Matomo archive cronjob.                                                                                                      | `5.3.2-1`                                                                                                                                                      |
| `matomocronArchive.cronSchedule`                       | Cron schedule for Matomo archiving job.                                                                                                    | `"5 * * * *"`                                                                                                                                                  |
| `matomocronArchive.environment.PHP_MEMORY_LIMIT`       | PHP memory limit for Matomo archive containers (e.g., 7168Mi). At least 7168Mi.                                                            | `7168Mi`                                                                                                                                                       |
| `matomocronArchive.environment.PHP_MAX_EXECUTION_TIME` | Maximum execution time for PHP scripts in archive cronjob (0 for unlimited).                                                               | `0`                                                                                                                                                            |
| `matomocronArchive.environment.PHP_MAX_INPUT_TIME`     | Maximum input time for PHP scripts in archive cronjob (0 for unlimited).                                                                   | `0`                                                                                                                                                            |
| `matomocronArchive.resources.requests.memory`          | Matomo archive container memory requests (e.g., 4Gi). At least 4Gi.                                                                        | `4Gi`                                                                                                                                                          |
| `matomocronArchive.resources.limits.memory`            | Matomo archive memory limit (e.g., 6Gi). Must be more than its PHP memory_limit.                                                           | `6Gi`                                                                                                                                                          |
| `matomocronLdapSync.image.repository`                  | Image repository for Matomo LDAP synchronization job.                                                                                      | `eeacms/matomo`                                                                                                                                                |
| `matomocronLdapSync.image.tag`                         | Image tag for Matomo LDAP synchronization job.                                                                                             | `5.3.2-1`                                                                                                                                                      |
| `matomocronLdapSync.cronSchedule`                      | Cron schedule for Matomo LDAP synchronization job.                                                                                         | `"10 1 * * *"`                                                                                                                                                 |
| `matomocronLdapSync.resources.requests.memory`         | Matomo LDAP sync job memory requests.                                                                                                      | `256Mi`                                                                                                                                                        |
| `matomocronLdapSync.resources.limits.memory`           | Matomo LDAP sync job memory limits.                                                                                                        | `256Mi`                                                                                                                                                        |
| `matomocronDeleteData.image.repository`                | Image repository for Matomo delete old raw data job.                                                                                       | `eeacms/matomo`                                                                                                                                                |
| `matomocronDeleteData.image.tag`                       | Image tag for Matomo delete old raw data job.                                                                                              | `5.3.2-1`                                                                                                                                                      |
| `matomocronDeleteData.cronSchedule`                    | Cron schedule for Matomo delete old raw data job.                                                                                          | `"0 23 * * *"`                                                                                                                                                 |
| `matomocronDeleteData.environment.PHP_MEMORY_LIMIT`    | PHP memory limit for the delete old raw data job.                                                                                          | `512Mi`                                                                                                                                                        |
| `matomocronDeleteData.environment.siteToDelete`        | ID of the site for which to delete old raw data. Set to 'all' to delete for all sites.                                                     | `"22"`                                                                                                                                                         |
| `matomocronDeleteData.environment.daysToKeep`          | Number of days to keep raw visitor log data.                                                                                               | `90`                                                                                                                                                           |
| `matomocronDeleteData.resources.requests.memory`       | Matomo delete data container memory requests (e.g., 512Mi). At least 512Mi.                                                                | `512Mi`                                                                                                                                                        |
| `matomocronDeleteData.resources.limits.memory`         | Matomo delete data container memory limit (e.g., 2Gi). Must be more than requests.                                                         | `2Gi`                                                                                                                                                          |
| `rsyncAnalytics.image.repository`                      | Image repository for rsync analytics.                                                                                                      | `eeacms/rsync`                                                                                                                                                 |
| `rsyncAnalytics.image.tag`                             | Image tag for rsync analytics.                                                                                                             | `2.6`                                                                                                                                                          |
| `rsyncAnalytics.cronSchedule`                          | Cron schedule for rsync analytics log import job.                                                                                          | `"5 * * * *"`                                                                                                                                                  |
| `rsyncAnalytics.storage`                               | Size of the persistent volume for rsync analytics import (e.g., 1Gi).                                                                      | `1Gi`                                                                                                                                                          |
| `rsyncAnalytics.storageClassName`                      | StorageClass for rsync analytics persistent volume. Leave empty for default.                                                               | `""`                                                                                                                                                           |
| `rsyncAnalytics.rsyncCommands`                         | Rsync command(s) to fetch logs. Example: `rsync -avz user@source:/logs/ /analytics/logs/1`.                                                | `"rsync -e 'ssh -p 2222 -o UserKnownHostsFile=/dev/null -o StrictHostKeyChecking=no' -avz --delete root@<IP>:<LOG_LOCATION_REMOTE> /analytics/logs/<SITE_ID>"` |
| `rsyncAnalytics.ssh_id_rsa`                            | SSH private key (id_rsa) for rsync. Paste your SSH private key. This is used for secure rsync operations.                                  | `REPLACEME`                                                                                                                                                    |
| `rsyncAnalytics.ssh_id_rsa_pub`                        | SSH public key (id_rsa.pub) for rsync. Paste the corresponding public key. Optional.                                                       | `REPLACEME`                                                                                                                                                    |
| `rsyncAnalytics.ssh_known_hosts`                       | Known Hosts content for rsync. Optional known_hosts content for verifying SSH targets.                                                     | `REPLACEME`                                                                                                                                                    |
| `rsyncAnalytics.ssh_config`                            | SSH Config content for rsync. Optional custom SSH config file contents.                                                                    | `REPLACEME`                                                                                                                                                    |
| `matomoAnalytics.image.repository`                     | Image repository for Matomo log analytics importer.                                                                                        | `eeacms/matomo-log-analytics`                                                                                                                                  |
| `matomoAnalytics.image.tag`                            | Image tag for Matomo log analytics importer.                                                                                               | `2.4`                                                                                                                                                          |
| `matomoAnalytics.cronSchedule`                         | Cron schedule for Matomo log analytics importer job.                                                                                       | `"30 0 * * *"`                                                                                                                                                 |
| `matomoAnalytics.resources.requests.memory`            | Matomo log analytics job memory requests.                                                                                                  | `512Mi`                                                                                                                                                        |
| `matomoAnalytics.resources.limits.memory`              | Matomo log analytics job memory limits.                                                                                                    | `1Gi`                                                                                                                                                          |

*Note: For parameters with `REPLACEME` as the default value, you must provide a value during installation.*
*Note: For `mariadb.commands` the default value is an array, please refer to `values.yaml` for the exact content.*
*Note: `NODATA` for memory requests/limits means that no specific request/limit is set by default.*

# Backup & recovery

## Backup

Before any major changes on the matomo application, you need to backup the configuration, the database and, if applicable, the plugins.

### Configuration backup

On any matomo container:

     $ cp /var/www/html/config/config.ini.php /bitnami/backup/config.ini.php.$( date +%F )

or, if you prefer to have the time included:

     $ cp /var/www/html/config/config.ini.php /bitnami/backup/config.ini.php.$( date +%F.%T ) 

### Plugins backup

On any matomo container:

     $ cp -r /var/www/html/plugins /bitnami/plugins.$( date +%F )

or, if you prefer to have the time included:

     $ cp -r /var/www/html/plugins /bitnami/plugins.$( date +%F.%T )



### Lock database ( enable maintenance mode)

To stop all writing in the database you need to:

#### *Disable tracking* - no new pages will be added to matomo. 


This needs to be present in the configuration:

```
             [Tracker]
             record_statistics = 0
```

The `record_statistics` line was added in the configuration with the default value(1) to make it's disabling easier:

     $ sed -i 's/^record_statistics.*/record_statistics = 0/' /var/www/html/config/config.ini.php
     $ grep record_statistics /var/www/html/config/config.ini.php

#### *Disable UI* - the UI will have a maintenance message so it will not be available.

This needs to be present in the configuration:

```
             [General]
             maintenance_mode = 1
```

The `maintenance_mode` line was added in the configuration with the default value (0) to make it's disabling easier:

     $ sed -i 's/^maintenance_mode.*/maintenance_mode = 1/' /var/www/html/config/config.ini.php
     $ grep maintenance_mode /var/www/html/config/config.ini.php

#### *Restart* the container(s) to apply the change.

#### Check

- *Tracking* - `/piwik.php` will respond with HTTP 503
- *UI* - `/index.php?module=API&method=API.getPiwikVersion`  will respond with HTTP 503


### Database backup -

On the mariadb container:


    $ mysqldump -p eea_matomo_db > /bitnami/sqldump.$(date +%F ).sql
      Enter password:

After you provide the root password, you will have the current database dump saved in the /bitnami volume.

Another solution is to use `rsync` on the /bitnami volume -  https://mariadb.com/kb/en/library/incremental-backup-and-restore-with-mariadb-backup/ or `mariabackup` utility - https://mariadb.com/kb/en/library/incremental-backup-and-restore-with-mariadb-backup/ 


## Recovery

### Database restore

#### Empty database, if necessary

On the mariadb container:

   $ mysql -p
     $ drop database eea_matomo_db;
     $ create database eea_matomo_db;

#### Restore database:

On the mariadb container:

   $ mysql -p eea_matomo_db < /bitnami/sqldump.<DATE>.sql

### Restore matomo data

When making changes in the /bitnami directory in the container, make sure that the correct permisions are given:

    $ chmod -R 755 /bitnami
    $ chown -R daemon:daemon /bitnami


#### Restore configuration

Matomo configuration is stored in `/var/www/html/config/config.ini.php`. If you changed any configuration regarding the database connection, you will need to manually update the restored file.

#### Restore other matomo data

1. Plugins - plugins are saved in `/var/www/html/plugins` directory 
2. Logo - the logo files are saved in `/opt/var/www/html/misc/user`
3. Geolite database - either you download it manually, or restore it in `/opt/var/www/html/misc` ( this location is  a volume )

### Disable maintenace mode - enable database writing

#### *Enable tracking* - new pages will be added to matomo.

This should to be present in the configuration:

```
             [Tracker]
             record_statistics = 1
```

The `record_statistics` line was added in the configuration with the default value(1) to make it's enabling/disabling easier:

     $ sed -i 's/^record_statistics.*/record_statistics = 1/' /var/www/html/config/config.ini.php
     $ grep record_statistics /var/www/html/config/config.ini.php

#### *Enable UI* - the UI will be available.

This should to be present in the configuration:

```
             [General]
             maintenance_mode = 0
```

The `maintenance_mode` line was added in the configuration with the default value (0) to make it's disabling easier:

     $ sed -i 's/^maintenance_mode.*/maintenance_mode = 1/' /var/www/html/config/config.ini.php
     $ grep maintenance_mode /var/www/html/config/config.ini.php

#### *Restart* the container(s) to apply the change.

#### Check 

- *Tracking* - `/piwik.php` will respond with HTTP 200
- *UI* - `/index.php?module=API&method=API.getPiwikVersion`  will respond with HTTP 200


## Log Analytics Import

This Helm chart provides components to facilitate importing web server logs into Matomo for analysis. This is primarily handled by the `rsyncAnalytics` and `matomoAnalytics` cronjobs.

**Overview:**

1.  **Rsync Logs (`rsyncAnalytics`):** A cronjob (`rsyncAnalytics.cronSchedule`) periodically fetches logs from a remote server using rsync over SSH. These logs are stored in a persistent volume (`rsyncAnalytics.storage`).
2.  **Import Logs (`matomoAnalytics`):** Another cronjob (`matomoAnalytics.cronSchedule`) processes the fetched logs and imports them into Matomo using Matomo's log import scripts.

**Configuration:**

To enable and configure log analytics import, you will need to set several parameters in your `values.yaml` or during Helm installation:

*   **`rsyncAnalytics.cronSchedule`**: Sets the schedule for the rsync job (fetching logs).
*   **`rsyncAnalytics.rsyncCommands`**: Defines the rsync command(s) to execute. This is where you specify the source server, paths, and destination within the `/analytics/logs/<SITE_ID>` directory on the PVC.
    *   *Example*: `"rsync -e 'ssh -p 2222 -o UserKnownHostsFile=/dev/null -o StrictHostKeyChecking=no' -avz --delete user@source-server.com:/path/to/logs/ /analytics/logs/1"` (replace `<SITE_ID>` with the target Matomo site ID).
*   **`rsyncAnalytics.storage`**: Size of the PVC for storing fetched logs.
*   **`rsyncAnalytics.storageClassName`**: (Optional) Storage class for the rsync PVC.
*   **SSH Configuration for Rsync:**
    *   `rsyncAnalytics.ssh_id_rsa`: The private SSH key (base64 encoded or direct multiline string) for the rsync job to connect to your log server. **This is mandatory for rsync to work.**
    *   `rsyncAnalytics.ssh_id_rsa_pub`: (Optional) The corresponding public SSH key.
    *   `rsyncAnalytics.ssh_known_hosts`: (Optional) Content for the `known_hosts` file to verify the SSH remote.
    *   `rsyncAnalytics.ssh_config`: (Optional) Custom SSH configuration for the rsync job.
*   **`matomoAnalytics.cronSchedule`**: Sets the schedule for the Matomo log import job.
*   **`matomo.token`**: The Matomo authentication token (auth token) for a user with appropriate permissions to import logs and write analytics data. This token is used by the log import scripts. You can find this in Matomo under 'Administration' -> 'Personal' -> 'API Authentication Token'.
*   **`logsHostLabels`**: (Optional) Allows you to schedule the Matomo Analytics (log import) jobs on specific nodes using host labels.

**Workflow:**

## Setting up log import flows

### Create a generic user that will be used to import logs, skip if already exists
Note the user name and password.

### Create separate site to import the logs to
Note the new site id, it will be used in the job configuration. Give the analytics user *write* access to it

### Prepare a remote rsync server with access to the logs
Make sure you add the ssh key from the existing *rsync-analytics* to the rsync server ( can be seen in docker logs). Note the location of the logs. Make sure you have access to it from the *rsync-analytics* container. Test:
     $ ssh -p 2222 <IP>


### Modify the exising Rsync commands variable to include the new flow
Add a new shell command. Should be in  the format:
     rsync -e 'ssh -p 2222 -o UserKnownHostsFile=/dev/null -o StrictHostKeyChecking=no' -avz --delete root@<IP>:<LOG_LOCATION_REMOTE> /analytics/logs/<NEW_SITE_ID>
   
   This command will be run every hour, make sure that the rsync server does not take the current, incomplete log.

### Matomo log import
https://github.com/eea/eea.docker.matomo-log-analytics
You don't need to change anything on this container, it should work by having the logs located in the new <SITE_ID> directory. This job will run every hour and will import all unprocessed ( or unsuccesfully processed) logs found in /analytics/logs/<SITE>/*


## Releases

### Version 3.19.3 - 18 December 2026
- Automated release of nginx:1.31.11 [EEA Jenkins - [`90e31d860`](https://github.com/eea/helm-charts/commit/90e31d860ca9eb9e1b5af2816be1ca914580ff6c)]

### Version 3.19.2 - 17 December 2026
- Matomo: patch for invalid SAML response [miahi - [`2617d2c78`](https://github.com/eea/helm-charts/commit/2617d2c787a06fe7d28b843bb2d0c71c6bdb3f2e)]

### Version 3.19.1 - 17 December 2026
- Matomo: run as non root [miahi - [`d79e23304`](https://github.com/eea/helm-charts/commit/d79e233043b6994e61892c5d051087bbe7d82302)]

### Version 3.19.0 - 16 December 2026
- Security changes [miahi - [`2da7e7b7e`](https://github.com/eea/helm-charts/commit/2da7e7b7e7402fc5c7571765c492fd8e77ae3fa5)]

### Version 3.18.5 - 26 November 2026
- Automated release of nginx:1.31.10 [Valentina Balan - [`e15abf6e8`](https://github.com/eea/helm-charts/commit/e15abf6e83c79625284fcc53aefe273642c43a19)]

### Version 3.18.4 - 20 November 2026
- Automated release of nginx:1.31.9 [EEA Jenkins - [`d5cf48e48`](https://github.com/eea/helm-charts/commit/d5cf48e4887fccdc7e76397e12c1feb166f38753)]

### Version 3.18.3 - 03 November 2026
- recreate matomo on configuration change [valentinab25 - [`d76f3203c`](https://github.com/eea/helm-charts/commit/d76f3203cc22ee59df708d5ec83097ffbeafe57f)]

### Version 3.18.2 - 03 November 2026
- Add more strict rules in nginx config [valentinab25 - [`fdb23acd5`](https://github.com/eea/helm-charts/commit/fdb23acd5a62c829d1d4203b8efb7d7e9618f08b)]

### Version 3.18.1 - 29 October 2026
- Fix default securityEnabled bug [valentinab25 - [`8e80d720e`](https://github.com/eea/helm-charts/commit/8e80d720ea30dbf847be6a7423151791f1fbfdec)]

### Version 3.18.0 - 22 October 2026
- Automated release of [eeacms/matomo:5.14.2](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`8a4211d87`](https://github.com/eea/helm-charts/commit/8a4211d876de2f046177b58d075b49cc3facf4a4)]

### Version 3.17.0 - 21 October 2026
- Automated release of [eeacms/matomo:5.14.1](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`3160471b0`](https://github.com/eea/helm-charts/commit/3160471b04321be6d7aeda772b9f731cc69298d5)]

### Version 3.16.2 - 30 September 2026
- fix tracking plugin [valentinab25 - [`cf261c5d`](https://github.com/eea/helm-charts/commit/cf261c5d9e0bca680ff7eae5d8336d44ab489d68)]

### Version 3.16.1 - 30 September 2026
- Add fpm healthchecks [valentinab25 - [`551ab2a7`](https://github.com/eea/helm-charts/commit/551ab2a7574f8ab51e91e4de9b566e4e64e9abdd)]

### Version 3.16.0 - 25 September 2026
- Automated release of [eeacms/matomo:5.14.0](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`39dcf04d`](https://github.com/eea/helm-charts/commit/39dcf04dda2636bb4abaf96f5ba847ac22924b53)]

### Version 3.15.2 - 25 June 2026
- Upgrade mariadb:10.11.18 [valentinab25 - [`bfb14d69`](https://github.com/eea/helm-charts/commit/bfb14d695cfd802236ebc4d3c9dfe9fa7ad503ba)]

### Version 3.15.1 - 25 June 2026
- Add mariadb config in values [valentinab25 - [`ab922852`](https://github.com/eea/helm-charts/commit/ab92285260fa98d2cc96419348e41151708aa9fa)]

### Version 3.15.0 - 24 June 2026
- Automated release of [eeacms/matomo:5.11.2](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`2fdb7d41`](https://github.com/eea/helm-charts/commit/2fdb7d418341cd0005de5883b400c6969c5c59e4)]

### Version 3.14.1 - 04 June 2026
- Fix healthcheck on matomo and nginx [valentinab25 - [`444b5ec0`](https://github.com/eea/helm-charts/commit/444b5ec03d6d4feb588aaaaf4009bd9eff8b2ac8)]

### Version 3.14.0 - 04 June 2026
- Automated release of [eeacms/matomo:5.10.1](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`5d00e294`](https://github.com/eea/helm-charts/commit/5d00e294c72cb4d4b38e9ac0d9a4eef377bd7eaa)]

### Version 3.13.1 - 03 June 2026
- Update nginx to 1.31.1 - Refs [#304237](https://taskman.eionet.europa.eu/issues/304237) [valentinab25 - [`5acc023f`](https://github.com/eea/helm-charts/commit/5acc023f13288df56802579e1e79207080a141ff)]

### Version 3.13.0 - 28 May 2026
- Automated release of [eeacms/matomo:5.10.0-1](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`1e13f1e5`](https://github.com/eea/helm-charts/commit/1e13f1e5857051710d91fb13c3dcefa621e17947)]

### Version 3.12.1 - 27 May 2026
- Added PHP limits in questions [miahi - [`6053ac57`](https://github.com/eea/helm-charts/commit/6053ac5720709c23efee26ae0ca9d7c58812cae9)]

### Version 3.12.0 - 27 May 2026
- Automated release of [eeacms/matomo:5.10.0](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`a1c8fbc7`](https://github.com/eea/helm-charts/commit/a1c8fbc7d381474d97a44e4b5b884887f9f51696)]

### Version 3.11.0 - 26 May 2026
- Automated release of [eeacms/matomo:5.9.0](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`de7009b1`](https://github.com/eea/helm-charts/commit/de7009b1eab5aa2a1978b84edab3673ceff21bdb)]

### Version 3.10.1 - 26 May 2026
- Added execution time and input time parameters [miahi - [`a507578d`](https://github.com/eea/helm-charts/commit/a507578d45df5615d9645f23fe653cbd67b8ae91)]

### Version 3.10.0 - 26 May 2026
- Automated release of [eeacms/matomo:5.8.0-2](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`6eb40917`](https://github.com/eea/helm-charts/commit/6eb409178ea1ebb3c859ab8170a48fffaaacb4a3)]

### Version 3.9.1 - 30 March 2026
- Minor MariaDB upgrade [miahi - [`beae087c`](https://github.com/eea/helm-charts/commit/beae087c69d523c45cb7c14261465f6884e9cbd8)]

### Version 3.9.0 - 30 March 2026
- Automated release of [eeacms/matomo:5.8.0-1](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`9ca7638d`](https://github.com/eea/helm-charts/commit/9ca7638d0285e2033a9f4cf57ba3b7988d9d4949)]

### Version 3.8.0 - 26 March 2026
- Automated release of [eeacms/matomo:5.7.1-19.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`e46365d2`](https://github.com/eea/helm-charts/commit/e46365d2daff3def1b76a213847a7f793a08db36)]

### Version 3.7.0 - 26 March 2026
- Automated release of [eeacms/matomo:5.7.1-18.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`839c3d55`](https://github.com/eea/helm-charts/commit/839c3d5518f1e1425ae7d02a841663859d0a161a)]

### Version 3.6.0 - 26 March 2026
- Automated release of [eeacms/matomo:5.7.1-17.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`acaa6073`](https://github.com/eea/helm-charts/commit/acaa60736ada645ae76781ba78d27200450f624e)]

### Version 3.5.0 - 25 March 2026
- Automated release of [eeacms/matomo:5.7.1-16.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`7ede4819`](https://github.com/eea/helm-charts/commit/7ede48196b23c85987bc6d223403feb348b63c28)]

### Version 3.4.0 - 25 March 2026
- Automated release of [eeacms/matomo:5.7.1-15.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`b0105e25`](https://github.com/eea/helm-charts/commit/b0105e25c77706499edb7313e74dcd24f931b197)]

### Version 3.3.0 - 25 March 2026
- Automated release of [eeacms/matomo:5.7.1-14.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`e2f36116`](https://github.com/eea/helm-charts/commit/e2f361161e0439cb49cbedc7e159005ad7cfdbdc)]

### Version 3.2.0 - 25 March 2026
- Automated release of [eeacms/matomo:5.7.1-13.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`9030f186`](https://github.com/eea/helm-charts/commit/9030f1862c89dca9a5669f13b67027b9ec7f7240)]

### Version 3.1.0 - 25 March 2026
- Automated release of [eeacms/matomo:5.7.1-12.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`67e09fba`](https://github.com/eea/helm-charts/commit/67e09fbaf6c6c4ff54e6d341f8be1ae1065aae78)]

### Version 3.0.1 - 25 March 2026
- Add letsencrypt network sec policy [valentinab25 - [`b6972e02`](https://github.com/eea/helm-charts/commit/b6972e026fbd3316c5ffa448b65c56a5b6aef0d6)]

### Version 3.0.0 - 24 March 2026
- Switched to official Matomo image [miahi - [`b28440d6`](https://github.com/eea/helm-charts/commit/b28440d6bd557c510434b28fe2180fbc8a90db19)]

### Version 2.13.0 - 24 March 2026
- Automated release of [eeacms/matomo:5.7.1-11.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`b25ebacb`](https://github.com/eea/helm-charts/commit/b25ebacb99165937060e21f65d2fe0b734b94437)]

### Version 2.12.0 - 24 March 2026
- Automated release of [eeacms/matomo:5.7.1-10.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`876432c0`](https://github.com/eea/helm-charts/commit/876432c0becf63cc9cb2049e97cc82a08feaa2db)]

### Version 2.11.0 - 24 March 2026
- Automated release of [eeacms/matomo:5.7.1-9.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`3c781526`](https://github.com/eea/helm-charts/commit/3c781526b6d9517663af726ddad2edf7f5f644b4)]

### Version 2.10.0 - 24 March 2026
- Automated release of [eeacms/matomo:5.7.1-8.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`bbc08f57`](https://github.com/eea/helm-charts/commit/bbc08f57a6ad067675cf5b512e479544ac00188b)]

### Version 2.9.0 - 24 March 2026
- Automated release of [eeacms/matomo:5.7.1-7.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`a65112d5`](https://github.com/eea/helm-charts/commit/a65112d54faaa82303e88dea685fe6ec04177307)]

### Version 2.8.0 - 24 March 2026
- Adapted the scheduled jobs [miahi - [`349cc61f`](https://github.com/eea/helm-charts/commit/349cc61f0b504013d25d20f5cb7c3c5d4993e2c5)]

### Version 2.7.0 - 23 March 2026
- Automated release of [eeacms/matomo:5.7.1-6.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`724c540a`](https://github.com/eea/helm-charts/commit/724c540a5f908d4061e3a2a1bf6cdb6e92aac2b7)]

### Version 2.6.0 - 23 March 2026
- Automated release of [eeacms/matomo:5.7.1-5.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`9f835004`](https://github.com/eea/helm-charts/commit/9f835004ac6594df8e6268b9b59542250a45e78d)]

### Version 2.5.0 - 23 March 2026
- Automated release of [eeacms/matomo:5.7.1-4.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`01f79e47`](https://github.com/eea/helm-charts/commit/01f79e47d1bc162d0be6179a7b49c2aa766f65ca)]

### Version 2.4.0 - 23 March 2026
- Automated release of [eeacms/matomo:5.7.1-3.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`aff996cc`](https://github.com/eea/helm-charts/commit/aff996cc11bd432d8cd9a5f6fbbed4ee0e364da1)]

### Version 2.3.1 - 23 March 2026
- Fix mount path typo [miahi - [`27f82d0f`](https://github.com/eea/helm-charts/commit/27f82d0f8b059b6b7d6d48b41a0c103ba9fdb323)]

### Version 2.3.0 - 23 March 2026
- Automated release of [eeacms/matomo:5.7.1-2.official](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`c91240c0`](https://github.com/eea/helm-charts/commit/c91240c088f4427079d7ea2cdc3bca60e3cce023)]

### Version 2.2.2 - 19 February 2026
- Fix netsecpol selectors [EEA Jenkins - [`38ce9c93`](https://github.com/eea/helm-charts/commit/38ce9c93c22a8057b73e68a2b07ed56cbad4392b)]

### Version 2.2.1 - 19 February 2026
- Add security, fix pull variable [EEA Jenkins - [`9dc572fd`](https://github.com/eea/helm-charts/commit/9dc572fd94a2b10ff9a84cac119a2c06675d3853)]

### Version 2.2.0 - 19 February 2026
- Automated release of [eeacms/matomo:5.7.1-1](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`1c3e25a2`](https://github.com/eea/helm-charts/commit/1c3e25a2d03e05f938479bdd3f0a42c2577299db)]

### Version 2.1.0 - 23 January 2026
- Automated release of [eeacms/matomo:5.6.2-2](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`976e0975`](https://github.com/eea/helm-charts/commit/976e0975f1e9de1d5986b982509fb049a3b587e1)]

### Version 2.0.0 - 23 January 2026
- Remove analytics, disable delete data, add multiple archivers [EEA Jenkins - [`80e33ba8`](https://github.com/eea/helm-charts/commit/80e33ba8959ee0c87a2d1785cac284e687447003)]

### Version 1.4.2 - 15 January 2026
- fix spacing [EEA Jenkins - [`02728872`](https://github.com/eea/helm-charts/commit/0272887207a8ac89092d0e835810126c5e256528)]

### Version 1.4.1 - 14 January 2026
- fix proxy timeout, mariadb move config to file [EEA Jenkins - [`6750f1df`](https://github.com/eea/helm-charts/commit/6750f1dfbac81595c05ec1c2264a23ae0eed200d)]

### Version 1.4.0 - 14 January 2026
- Automated release of [eeacms/matomo:5.6.2-1](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`8b2d688f`](https://github.com/eea/helm-charts/commit/8b2d688fe52cbb48684cc5bea7cab1768aaf4b28)]

### Version 1.3.1 - 18 December 2025
- Release of dependent chart postfix:3.2.0 [EEA Jenkins - [`5e02f7d4`](https://github.com/eea/helm-charts/commit/5e02f7d414b77326cbc0eec5a6e0b3788b959975)]

### Version 1.3.0 - 30 October 2025
- Automated release of [eeacms/matomo:5.5.1-1](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`adfb6819`](https://github.com/eea/helm-charts/commit/adfb68190e3ca633175e1ee3c025ef6c1b960f0e)]

### Version 1.2.1 - 09 October 2025
- Remove replica count so it keeps on upgrade [valentinab25 - [`2928b79a`](https://github.com/eea/helm-charts/commit/2928b79ae90150c1722f76dcd36edb7da2cecddc)]

### Version 1.2.0 - 08 October 2025
- Automated release of [eeacms/matomo:5.4.0-2](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`f166cc9d`](https://github.com/eea/helm-charts/commit/f166cc9de2872a0c8f55ca204e7d4768fdfb54be)]

### Version 1.1.0 - 26 September 2025
- Automated release of [eeacms/matomo:5.4.0-1](https://github.com/eea/eea.docker.matomo/releases) [EEA Jenkins - [`c5a1c96f`](https://github.com/eea/helm-charts/commit/c5a1c96f6c983c2b2e875d47f0d9396a799d7f1a)]

### Version 1.0.17 - 15 September 2025
- Add missing update script [valentinab25 - [`55f7c2c7`](https://github.com/eea/helm-charts/commit/55f7c2c7dd6297f36f24881b7a66e4f8d13ea68d)]

### Version 1.0.16 - 29 August 2025
- Set job history to 1 fail, 1 succ [valentinab25 - [`9ca15bb1`](https://github.com/eea/helm-charts/commit/9ca15bb1132424e66a58b72190d71de8471046fa)]

### Version 1.0.15 - 28 August 2025
- Add annotations with IP to checkmk [valentinab25 - [`0eafb235`](https://github.com/eea/helm-charts/commit/0eafb23592aa99e1d84f2b11181404cb4e44c943)]

### Version 1.0.14 - 28 August 2025
- fix backoffLimit [valentinab25 - [`ca677e31`](https://github.com/eea/helm-charts/commit/ca677e314af4dfcaa75b75eb799ea8706ed3181b)]

### Version 1.0.13 - 28 August 2025
- Fix port checkmk [valentinab25 - [`bae02b10`](https://github.com/eea/helm-charts/commit/bae02b10601184bf8241c3af8bfbb930c9ed15df)]

### Version 1.0.12 - 28 August 2025
- Refactor images, mariadb service [valentinab25 - [`860408dd`](https://github.com/eea/helm-charts/commit/860408ddf68136eff5c3b313f1670622b1e79cd9)]

### Version 1.0.11 - 28 August 2025
- Added Entra ID user sync in ldapsync [miahi - [`7d8f0b68`](https://github.com/eea/helm-charts/commit/7d8f0b689fe96461f3b63913cd528d2f4dfeec7f)]

### Version 1.0.10 - 27 August 2025
- Add backoffLimit to not restart archiving [valentinab25 - [`0c8ba7b7`](https://github.com/eea/helm-charts/commit/0c8ba7b772389c0d7f204f6b430e102297cf1574)]

### Version 1.0.9 - 27 August 2025
- Fix configuration storage [valentinab25 - [`125522d3`](https://github.com/eea/helm-charts/commit/125522d3f782f8197c31af78d93e39b71fb27b6c)]

### Version 1.0.8 - 27 August 2025
- Fix typo [valentinab25 - [`df00ce4f`](https://github.com/eea/helm-charts/commit/df00ce4f6c90f62bc4e8abf4fa8bc01df5e156a1)]

### Version 1.0.7 - 27 August 2025
- Remove secrets [valentinab25 - [`aebfeebf`](https://github.com/eea/helm-charts/commit/aebfeebf143ff37ab456753781f1f0170c3a7f35)]

### Version 1.0.6 - 27 August 2025
- add tmp volume for archive [valentinab25 - [`cf22209b`](https://github.com/eea/helm-charts/commit/cf22209bad6f867c9747678279f17b330ec3b52c)]

### Version 1.0.5 - 27 August 2025
- Move healthchecks to values [valentinab25 - [`cb093518`](https://github.com/eea/helm-charts/commit/cb093518f8a8fa90b587a352f389a94a7bff62c7)]

### Version 1.0.4 - 25 August 2025
- Release of dependent chart postfix:3.1.0 [EEA Jenkins - [`e4261cca`](https://github.com/eea/helm-charts/commit/e4261cca8271ffef5569c30648a2f57901398dd6)]

### Version 1.0.3 - 25 August 2025
- Fix healthchecks [valentinab25 - [`50273c72`](https://github.com/eea/helm-charts/commit/50273c72968de0420e349681921f895ab35cd966)]

### Version 1.0.2 - 30 July 2025
- Update variables [valentinab25 - [`4b5e7d19`](https://github.com/eea/helm-charts/commit/4b5e7d1974b125b141a9d8c96d747f09afaeeddc)]

### Version 1.0.1 - 30 July 2025
- Small fixes [valentinab25 - [`1ec14065`](https://github.com/eea/helm-charts/commit/1ec14065fa01197e6d6f328e9df9965780771d21)]

### Version 1.0.0
- First draft
