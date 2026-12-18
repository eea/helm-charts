## EEA Taskman docker setup
Taskman is a web application based on [Redmine](http://www.redmine.org) that facilitates Agile project management for EEA and Eionet software projects. It comes with some plugins and specific Taskman Redmine theme.

### Horizontal scaling and performance tuning

Use the settings below together when scaling Redmine web pods.

1) Keep one stable session secret across all replicas

  - Set `redmine.environment.SECRET_KEY_BASE` to a fixed value (do not rotate on each pod restart).

2) Use shared persistent volumes when `redmine.replicas > 1`

  - Set these to shared RWX claims:
    - `storage.filesDir.existingClaim`
    - `storage.tmpDir.existingClaim`
    - `storage.github.existingClaim`
    - `storage.plugins.existingClaim`
  - For existing installations, reusing the existing `...-redmine-ss-0` claims is supported.

3) Tune Puma and DB pool together

  - `redmine.environment.WEB_CONCURRENCY`: number of Puma workers per pod.
  - `redmine.environment.RAILS_MAX_THREADS`: threads per worker.
  - `redmine.environment.REDMINE_DB_POOL`: should be at least `WEB_CONCURRENCY * RAILS_MAX_THREADS` for each web pod, plus headroom for jobs.
  - Practical start values per web pod: `WEB_CONCURRENCY=2`, `RAILS_MAX_THREADS=5`, `REDMINE_DB_POOL=20-30`.

4) Tune nginx fronting Redmine

  - `httpd.replicas`: number of nginx pods in front of Redmine.
  - Keep `proxy_next_upstream` enabled for transient upstream failures.
  - If nginx config changes, restart nginx deployment on older releases that mount config via `subPath`.

5) Validate after each change

  - Check external and internal status codes.
  - Check nginx logs for upstream reset errors.
  - Confirm Redmine endpoints are healthy.

### Taskman stack variables

Set `redmine.environment.ENTRA_ID_EXCLUSIVE` to the string `"true"` to disable
password authentication when using the Entra ID plugin. It defaults to `"false"`.
API keys continue to work. Restart the Redmine pod after changing this value.

1. RESTART_CRON - Crontab schedule (for example 0 2 * * *) to stop redmine container, will be started by Rancher ( not recreated), not mandatory
1. INCOMING_MAIL_API_KEY - Incoming mail API key: Administration -> Settings -> Incoming email - API key
1. REDMINE_SMTP_HOST - Default SMTP host for outgoing email ( default postfix )
1. REDMINE_SMTP_PORT - Default SMTP port for outgoing email ( default 25 )
1. REDMINE_SMTP_DOMAIN - Default SMTP domain for outgoing email ( default eionet.europa.eu )
1. REDMINE_SMTP_TLS - Default SMTP TLS enabled for outgoing email ( default true )
1. REDMINE_SMTP_STARTTLSAUTO - Default SMTP SSL enabled for outgoing email ( default true )
1. T_EMAIL_HOST - Taskman email configuration: hostname
1. T_EMAIL_PORT - Taskman email configuration: port
1. T_EMAIL_USER - Taskman email configuration: user
1. T_EMAIL_PASS - Taskman email configuration: user password
1. H_EMAIL_HOST - Helpdesk email configuration: hostname
1. H_EMAIL_PORT - Helpdesk email configuration: port
1. H_EMAIL_USER - Helpdesk email configuration: username
1. H_EMAIL_PASS - Helpdesk email configuration: user password
1. SYNC_API_KEY - GitHub synchronisation API KEY. Can be found under /settings?tab=repositories
1. PLUGINS_URL - Plugins location SVN URL. The SVN URL that point to the folder where the PRO plugins are located
1. PLUGINS_USER - Plugins SVN User. 
1. PLUGINS_PASSWORD - Plugins SVN User Password.
1. DB_NAME - Redmine Mysql database name. 
1. DB_USERNAME - Redmine database username. 
1. DB_PASSWORD - Redmine database user password. 
1. DB_ROOT_PASSWORD - Redmine database server root password.
1. DB_DUMP_TIME - Time to start database backup. UTC time, formatted as a 4 digit number
1. DB_DUMP_FREQ - Frequency of backup. Minutes between backups, set 1440 for daily
1. DB_DUMP_FILENAME - Database backup filename. The name of the database dump file
1. TZ - Time zone.
1. POSTFIX_RELAY - Postfix SMTP relay, not used in development mode
1. POSTFIX_PORT - Postfix SMTP relay port, not used in development mode
1. POSTFIX_USER - Postfix user used to send email, not used in development mode
1. POSTFIX_PASS - Postfix password used for MTP_USER, not used in development mode

### Access model: public host with source-IP-guarded API

Since 0.53.1 Taskman has a single entry point: `redmine.hostname`
(e.g. taskman.eionet.europa.eu). There is no dedicated API subdomain.

The API is the set of `.json`/`.xml` requests (e.g. /issues.json, /journals.json),
typically key-based via `?key=...` in the query string or an
`Authorization: Token key=...` header. The nginx **API guard**
(`ingress.apiGuard`, on by default) rejects every `.json`/`.xml` request with **403**
unless the source IP is in `ingress.apiGuard.whitelistSourceRange` (comma-separated
CIDRs/hosts). The guard is flat: it covers key-based API calls and UI AJAX alike, so
browsers outside the whitelisted networks lose `.json` calls. The web UI (HTML) and
non-`.json` paths are unaffected. Exceptions (browser UI features that legitimately
call `.json`): the public helpdesk widget's endpoints (`/helpdesk_widget/*.json`, e.g.
`load_form.json`, while `ingress.widget.enabled` is true) and the redmine_contacts deals
board (`/deals/*.json`, drag & drop status updates) — they are exempted in the nginx
config before the guard.

To whitelist an integration that calls the API (e.g. OTRS), add its exact source IP to
`ingress.apiGuard.whitelistSourceRange` and re-deploy:

    ingress:
      apiGuard:
        enabled: true
        whitelistSourceRange: 192.168.60.0/22,192.168.64.0/21,10.50.7.57

Notes:
- The earlier dedicated API host (`ingress.api`, 0.51.8-0.53.1) is retired: its
  ingress template and values are removed. Environments that ran it (02pre) lose the
  API host at their next chart upgrade; API consumers move to the public host and
  their source IPs go into `ingress.apiGuard.whitelistSourceRange`.
- `ingress.apiGuard.enabled: false` disables the guard entirely (pre-0.53.1 behavior).

### Setting up Taskman development replica

1) Copy the .zip archives containing the paid plugins into an SVN folder

3) Add Taskman stack, using the development variable values ( special care with email configuration options)

4) Start the stack

4) If a development stack already exists, backup the database table `settings`. This should be done using the first step from the [restore procedure](#by-script)

4) Stop Redmine & MySQL services

5) Sync data from production:

    - Redmine files [Import Taskman files](https://github.com/eea/eea.docker.taskman#import-taskman-files)
    - MySQL database [Import Taskman database](https://github.com/eea/eea.docker.taskman#import-taskman-database)
    - Set development settings after a production [database restore](#set-development-settings-after-a-production)
    
6) Start Mysql

7) Give user administrator rights, if necessary. Execute shell on taskman-mysql-1 container.

        $ mysql -u<MYSQL_ROOT_USER> -p<MYSQL_ROOT_PASSWORD> <MYSQL_DB_NAME>           
        $ update users set admin=1 where login=<USER_NAME>;
        $ exit

11) Setup network and firewall to allow access of the devel host on the EEA email accounts.

    - Get <H_EMAIL_HOST> and <H_EMAIL_PORT> values from .email.secret file
    - Check 
    ```
    $ telnet <H_EMAIL_HOST> <H_EMAIL_PORT>
    ```
    - If telnet command unsuccesfull, create issue in Infrastructure project to solve this
   
9) Start Redmine services

### Set development settings after a production

#### By script

This script is an alternative to the manual restore steps described lower. Works for redmine > 4.1

0) **Before** the database restore, save the settings in a file:

       mysqldump --skip-add-drop-table --skip-add-locks --no-create-info --replace --user=root --password="$MYSQL_ROOT_PASSWORD" redmine settings --where="name in ('mail_from', 'plugin_redmine_contacts', 'sys_api_key', 'plugin_redmine_contacts_helpdesk','host_name', 'plugin_redmine_drawio', 'plugin_redmine_banner', 'mail_handler_api_key')" > /var/lib/mysql/export_settings.sql
       
1) Database backup ( save in `/var/lib/mysql/backup_$(date '+%F').sql.tar.gz`) and restore ( `prodbackup.sql`) commands:

       mysqldump -u root -p$MYSQL_ROOT_PASSWORD --add-drop-table $MYSQL_DATABASE > /var/lib/mysql/backup_$(date '+%F').sql
       tar -czvf backup_$(date '+%F').sql.tar.gz backup_$(date '+%F').sql
       mysql -u root -p$MYSQL_ROOT_PASSWORD $MYSQL_DATABASE  < prodbackup.sql

2) **After** the database restore:

    - Create script to update ids in settings in case they were changed ( not likely, but it's important to keep them consistent) and run it 

          cd /var/lib/mysql/
          mysql -N --password="$MYSQL_ROOT_PASSWORD" redmine -e "select concat(\"sed -i \\\"s/([0-9]*,'\",name,\"'/(\",id,\",'\",name,\"'/g\\\" export_settings.sql\") from settings where name in ('mail_from', 'plugin_redmine_contacts', 'sys_api_key', 'plugin_redmine_contacts_helpdesk','host_name', 'plugin_redmine_drawio', 'plugin_redmine_banner', 'mail_handler_api_key');" > execute_id_replacement.sh
          chmod 755 execute_id_replacement.sh
          ./execute_id_replacement.sh

    - Run the update of the settings 

          mysql --password="$MYSQL_ROOT_PASSWORD" redmine < export_settings.sql

#### Manually from the taskman website

1) Disable helpdesk email accounts from the following Taskman projects ( needs to be done only if database was copied from production):

    - check via Redmine REST API where Helpdesk module is enabled
      - http://YOUR_TASKMAN_DEV_HOST/projects.xml?include=enabled_modules&limit=1000
        - <enabled_module id="111" name="contacts"/>
        - <enabled_module id="222" name="contacts_helpdesk"/>
      - currentlly the projects REST API is not showing all the projects. This are the known projects where the Helpdesk module is enabled:
        - zope (IDM2 A-Team)
        - it-helpdesk (IT Helpdesk)
        - ied (CWS support)
      - alternativelly you can connect to the MySQL server and do the following queries:
        - select * from enabled_modules where name='contacts_helpdesk';
        - select * from enabled_modules where name='contacts';
        - select identifier, name, id from projects where id in ( select project_id from enabled_modules where name='contacts_helpdesk' union all select project_id from enabled_modules where name='contacts');
        
    - delete *Incoming mail server* settings ( from *Mail server settings* )  from all projects excluding zope found in previous step using the following url: http://YOUR_TASKMAN_DEV_HOST:8080/projects/<PROJECT_IDENTIFIER>/settings/helpdesk 


9) If the database was copied from production, change the following settings to set-up the development mail account  :

    - http://YOUR_TASKMAN_DEV_HOST/projects/zope/settings/helpdesk :
        -  From address: support.taskmannt AT eea.europa.eu 
        -  User name: support.taskmannt AT eea.europa.eu
        -  Password  

    - http://YOUR_TASKMAN_DEV_HOST/settings/plugin/redmine_contacts_helpdesk?tab=general ( From address: support.taskmannt AT eea.europa.eu )
    - http://YOUR_TASKMAN_DEV_HOST/settings?tab=notifications ( Emission email address: taskmannt AT eionet.europa.eu )

10) If the database was copied from production, set the banner to  development message

    - http://YOUR_TASKMAN_DEV_HOST/settings/plugin/redmine_banner ( Banner message: This is a Taskman development replica, please do not use/login if you are not part of the development team.)
    
    
12) Change the following settings:

    - http://YOUR_TASKMAN_DEV_HOST/settings?tab=general ( Host name and path: YOUR_TASKMAN_DEV_HOST )
    

13) Update HELPDESK_EMAIL_KEY variable with API key:

    - add value from http://YOUR_TASKMAN_DEV_HOST/settings?tab=mail_handler, "API key" to HELPDESK_EMAIL_KEY
       

14) Test e-mails using mailtrap on the folowing address: http://YOUR_TASKMAN_DEV_HOST:EXPOSED_PORT


15) Configure drawio development url here: https:/YOUR_TASKMAN_DEV_HOST/settings/plugin/redmine_drawio ( needs to be done only if database was copied from production) 


### First time installation of the Taskman stack on Production

Add the certificate to rancher 

1) Copy the .zip archives containing the paid plugins into an SVN folder

3) Add Taskman stack, using the production variable values

4) Start the stack

5) Follow [import existing data](#import-existing-data) if you need to import existing data

6) Add a loadbalancer service to the taskman/apache service, using a certificate for https 

7) Configure drawio loadbalancer service to the taskman/drawio service, on port 8080, using a certificate for https

[Start updating Taskman](#upgrade-procedure) if you updated the Redmine version or if you updated the Redmine's plugins.

#### Import existing data

If you already have a Taskman installation then follow the steps below to import the files and mysql db into the data containers.

For rancher rsync instructions follow this [wiki](https://github.com/eea/eea.docker.rsync/blob/master/Readme.md#rsync-data-between-containers-in-rancher)

##### Import Taskman files

Copy Taskman files from one instance ( ex. production ) to another ( ex. replica) . For rancher, use the steps bellow and the  [wiki](https://github.com/eea/eea.docker.rsync/blob/master/Readme.md#rsync-data-between-containers-in-rancher)

1. Start **rsync client** on host from where do you want to migrate data (ex. production)

  ```
    $ docker run -it --rm --name=r-client \
                 --volumes-from=eeadockertaskman_redmine_1 \
             eeacms/rsync sh
  ```

2. Start **rsync server** on host from where do you want to migrate data (ex. devel)

  ```
    $ docker run -it --rm --name=r-server -p 2222:22 \
                 --volumes-from=eeadockertaskman_redmine_1 \
                 -e SSH_AUTH_KEY="<SSH-KEY-FROM-R-CLIENT-ABOVE>" \
             eeacms/rsync server
  ```

3. Within **rsync client** container from step 1 run:

  ```
    $ rsync -e 'ssh -p 2222' -avz /usr/src/redmine/files/ root@<TARGET_HOST_IP_ON_DEVEL>:/usr/src/redmine/files/
  ```

4. Close **rsync client**

  ```
    $ CTRL+d
  ```

5. Close **rsync server**

  ```
    $ docker kill r-server
  ```

##### Import Taskman database

Uses the  MYSQL_ROOT_PASSWORD and MYSQL_DATABASE from the docker container environment of the database.

1. Make a dump of the database from source server.

  ```
    $ docker exec -it eeadockertaskman_mysql_1 bash
      mysqldump -u root -p$MYSQL_ROOT_PASSWORD --add-drop-table $MYSQL_DATABASE > /var/lib/mysql/backup_$(date '+%F').sql
      cd /var/lib/mysql/
      tar -czvf backup_$(date '+%F').sql.tar.gz backup_$(date '+%F').sql
      $ exit
  ```

2. Start **rsync client** on source server

  ```
    $ docker run -it --rm --name=r-client \
                 --volumes-from=eeadockertaskman_mysql_1 \
             eeacms/rsync sh
  ```

3. Start **mysql** and the **rsync server** on destination server

> The eeadockertaskman_mysql_1 container must be started, check documentation for start command

> <SSH-KEY-FROM-R-CLIENT-ABOVE> must contain "ssh-rsa ..."

  ```
    $ docker run -it --rm --name=r-server -p 2222:22 \
                 --volumes-from=eeadockertaskman_mysql_1 \
                 -e SSH_AUTH_KEY="<SSH-KEY-FROM-R-CLIENT-ABOVE>" \
             eeacms/rsync server
  ```

4. Sync mysql dump. Within **rsync client** container from step 2 (source server) run:

  ```
    $ scp -P 2222 /var/lib/mysql/backup_$(date '+%F').sql root@<TARGET_HOST_IP_ON_DEVEL>:/var/local/backup/
    $ exit
  ```
  
5. Close **rsync client**

  ```
    $ CTRL+d
  ```
  
6. Import the dump file (on destination server)

  ```
    $ docker exec -it eeadockertaskman_mysql_1 bash
      mysql -u root -p$MYSQL_ROOT_PASSWORD $MYSQL_DATABASE  < backup_$(date '+%F').sql
      exit
  ```

7. Close **rsync server**

  ```
    $ docker kill r-server
  ```

#### Email settings - tested on Development/Testing installation

**IMPORTANT:** test first if the email notification are sent!
Use first time the email development accounts.

Features to be tested:

* create ticket via email
* create ticket for Helpdesk
* receive email notification on content update
* email issue reminder notification

Verify in mailtrap if the emails are sent correctly.

### Upgrade procedure

1) Create new release in Rancher Catalog Taskman.

1) Make a backup of database - Run on mysql container

       $ mysqldump -u<MYSQL_ROOT_USER> -p<MYSQL_ROOT_PASSWORD> --add-drop-table <MYSQL_DB_NAME> > /var/local/backup/taskman.sql
      
1) If possible, pull latest version of Redmine to minimize waiting time during the next step

       $ docker pull eeacms/redmine:<imagetag>

1) Backup existing plugins and remove them from SVN directory

1) Upgrade the Taskman stack to the new version, making sure the variables are correct.


#### Upgrade Redmine version

Start updating Taskman ( if necessary - by default, `gosu redmine rake db:migrate` is run on start )

    $ docker exec -it eeadockertaskman_redmine_1 bash
    $ bundle exec rake db:migrate RAILS_ENV=production

If required by the migrate, run 

    $ bundle install

Finish upgrade

    $ bundle exec rake tmp:cache:clear tmp:sessions:clear RAILS_ENV=production

Restart Redmine service

#### Upgrade plugins

1. For free plugins, you need to modify Dockerfile. For paid ones, you need to add them to the SVN folder, and modify plugins.cfg file in Redmine.

2. Create a new Redmine image

3. Add a new template in Taskman Rancher Catalog with the new image

4. Upgrade it on the development replica and test it

5. Upgrade on the production


#### Manual Upgrade Redmine's plugins (not recommended)
    
Copy the source code to the plugins directory in Redmine, then run:    

    $ bundle install --without development test
    $ bundle exec rake redmine:plugins:migrate RAILS_ENV=production

## How-tos
### How to add repository to Redmine

*Prerequisites*: You have "Manager"/"Product Owner"-role in your <Project>.

1) Within Redmine Web Interface of your project: Settings > Repositories > Add new repository

    - SCM: Git
    - Identifier: eea-mypackage
    - Path to repository: /var/local/redmine/github/eea.mypackage.git

<pre>
All local repositories within */var/local/redmine/github* folder are synced automatically
from https://github.com/eea every 5 minutes (see */etc/chaperone.d/chaperone.conf* and
*/var/local/redmine/crons/redmine_github_sync.sh*) so you don't have to add them manually on server side.
</pre>

2) Update users mapping for your new repository:

    - Within Redmine Web Interface > Projects > <Project> > Settings > Repositories click on *Users* link available for your new repository and Update missing users

If it still doesn't update automatically after a while:

* login to the docker host and become root
* enter the Redmine container (docker exec -it eeadockertaskman_redmine_1 bash)
* cd /var/local/redmine/github
* git clone --mirror https://github.com/eea/eea.mypackage.git
* cd eea.mypackage.git
* git fetch --all
* chown -R apache.apache .

You can "read more":http://www.redmine.org/projects/redmine/wiki/HowTo_keep_in_sync_your_git_repository_for_redmine

### How to add check Redmine's logs

Use [Graylog](https://logs.eea.europa.eu/)


### How to manually sync LDAP users/groups

If you want to manually sync LDAP users and/or groups you need to run the following rake command inside the Redmine container:

    $ bundle exec rake -T redmine:plugins:ldap_sync

For more info see the [LDAP sync documentation](https://github.com/eea/redmine_ldap_sync#rake-tasks)


### How to uninstall Redmine Premium plugins

On Redmine container:

    $ bundle exec rake redmine:plugins:migrate NAME=redmine_plugin-name VERSION=0 RAILS_ENV=production

Remove it from configuration file ( plugins.cfg ), follow the upgrade [steps])(#upgrade-plugins)

### How to uninstall Redmine plugins

1) Uninstall plugin 

       $ bundle exec rake redmine:plugins:migrate NAME=redmine_plugin-name VERSION=0 RAILS_ENV=production
     
2) Remove the plugin from docker image, follow the upgrade [steps])(#upgrade-plugins)

### How to make changes on Taskman theme

Under Redmine container follow the next steps:

1) Upgrade the current packages to the latest version.
```
apt update
apt-get install curl
```
2) Installing Node.js
```
apt-get install software-properties-common
curl -sL https://deb.nodesource.com/setup_8.x | bash -
apt-get install nodejs npm
```
3) Make sure you have successfully installed node.js and npm on your system
```
node --version
npm --version
```
4) Install Grunt
```
npm install -g grunt
```
5) This will install Grunt globally on your system. Run command to check the version installed on your system.
```
grunt --version
```

After you installed node, npm and grunt, under Redmine theme follow the next steps:
```
cd /usr/src/redmine/public/themes/taskman.redmine.theme
```
1) Install project dependencies
```
npm install
```
2) Run Grunt
```
grunt
```

### Enabling database cipher

Redmine can encrypt sensitive database columns at rest (aes-256-cbc):
`repositories.password` (SCM credentials), `auth_sources.account_password`
(LDAP/IMAP) and `users.twofa_totp_key` (2FA). This chart exposes the feature
through `redmine.databaseCipherKey`:

- **empty (default) = no-op**: no ConfigMap is created, no mounts are added,
  behavior is exactly as before.
- **set to a key**: a `taskman-redmine-configuration-cm` ConfigMap is created
  holding the full `config/configuration.yml` (mirrored from the image
  sample) with `database_cipher_key` set. The image ships
  `/usr/src/redmine/config/configuration.yml` as a symlink to
  `/var/local/redmine/configuration.yml` (the `redmine-local` emptyDir), and
  `/start_redmine.sh` rewrites that file's SMTP block in place at every
  boot, so a `configuration-seed` init container simply copies the ConfigMap
  file to `/var/local/redmine/configuration.yml` in the web and jobs
  workloads — no file mounts, and the entrypoint finds the key in place.
  The migrate job is a pre-upgrade hook that runs before the ConfigMap
  exists, and `db:migrate`/assets precompile do not touch the encrypted
  columns, so it does not get any of this. A `checksum/cipher` pod
  annotation rolls the deployments when the key changes.

The effective AES key is `SHA256(your key)` truncated to 32 bytes, so the
value itself only needs to be long and random.

Enabling it on a running instance (e.g. 02pre):

```
# 1) generate a key
openssl rand -hex 32

# 2) put it in your values file
#    redmine:
#      databaseCipherKey: "<key>"

# 3) helm upgrade — pods roll, configuration.yml now carries the key
helm upgrade taskman ./taskman-<version>.tgz -n taskman -f values.yaml

# 4) one-time backfill (encrypt the existing values; idempotent, safe to re-run)
kubectl exec -n taskman deploy/taskman-redmine-dpl -- sh -lc \
  'cd /usr/src/redmine && RAILS_ENV=production bundle exec rake db:encrypt'

# 5) verify the values are now prefixed with aes-256-cbc:
kubectl exec -n taskman taskman-mysql-ss-0 -- \
  mysql -uroot -p"$MYSQL_ROOT_PASSWORD" redmine -N \
  -e "SELECT LEFT(password,15) FROM repositories WHERE password<>'' LIMIT 3;
      SELECT LEFT(account_password,15) FROM auth_sources WHERE account_password<>'' LIMIT 3;
      SELECT LEFT(twofa_totp_key,15) FROM users WHERE twofa_totp_key<>'' LIMIT 3;"
```

Notes:

- Until the backfill runs, the app reads the old plaintext values fine (the
  cipher layer passes values without the `aes-256-cbc:` prefix through), so
  step 3 is safe to do while users are online; do step 4 soon after.
- Losing the key makes encrypted values unreadable. Back up the key with your
  secrets (it lives in the ConfigMap / your values file).
- To rotate: `rake db:decrypt`, change `databaseCipherKey`, `helm upgrade`,
  `rake db:encrypt`.
- `users.password` (bcrypt) is not covered by the cipher — it stays hashed as
  before.

### Specific plugins documentation

* [Agile plugin](http://www.redminecrm.com/projects/agile/pages/1).
* [Checklists plugin](https://www.redminecrm.com/projects/checklist/pages/1).
* [LDAP Sync plugin](https://github.com/eea/redmine_ldap_sync).


## Releases

### Version 0.55.1 - 18 December 2026
- Fix recurring config delivery in the jobs container: write `/opt/recurring/recurring.yml` to the symlink target `/var/local/redmine/recurring.yml` instead of through the symlink (coreutils >= 9.0 `cp` refuses to write through a dangling symlink, and `/var/local/redmine` is a fresh `emptyDir` per pod, so startup silently fell back to the 3-task sample config and the SolidQueue scheduler crash-looped on the `taskman_default_mailbox` upsert); fail loudly (`set -eu`) instead of the silent sample fallback [opencode - [`e0c9b9963`](https://github.com/eea/helm-charts/commit/e0c9b9963749a4f1b080efa1622dfd37a65142fb)]
- Seed the cron scripts into the `redmine-local` emptyDir via a `crons-seed` initContainer (the image ships them at `/var/local/redmine/crons`, which the `emptyDir` mount hides in the jobs container, so `taskman_mail` could not find `/var/local/redmine/crons/taskman_email.sh`) [opencode - [`1af45e1b1`](https://github.com/eea/helm-charts/commit/1af45e1b12d9855844d9ef994ec027289bc3239c)]

### Version 0.55.0 - 17 December 2026
- Automated release of [eeacms/redmine:6.1.7-1.9](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`5cd3a69ba`](https://github.com/eea/helm-charts/commit/5cd3a69ba3b8f4adb8238a28f0b181feb1b466fd)]

### Version 0.54.0 - 17 December 2026
- Automated release of [eeacms/redmine:6.1.7-1.8](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`657b33c82`](https://github.com/eea/helm-charts/commit/657b33c8246878426e30f9db5324d7513854f31f)]

### Version 0.53.2 - 16 December 2026
- taskman: retire the dedicated API host (ingress.api); the flat public-host apiGuard is the single API whitelist
- templates/taskman-api-ingress.yaml: removed
- values.yaml: - ingress.api {enabled, host, certificate, tls, whitelistSourceRange}
- templates/httpd-configmap.yaml: $is_api_host map + $api_reject composite removed; guard = geo $api_src_allow + if ($api_src_allow = 0) return 403
- README.md: access-model section rewritten for the single public host [Silviu Panaite - [`6fda7c465`](https://github.com/eea/helm-charts/commit/6fda7c465608b7d99a3be6a9cc4ee07f3c98cda2)]

### Version 0.53.1 - 16 December 2026
- taskman: whitelist public-host *.json/*.xml by source IP (apiGuard, on by default)
- values.yaml: + ingress.apiGuard {enabled: true, whitelistSourceRange: "192.168.60.0/22,192.168.64.0/21,10.92.24.0/21,10.50.0.0/16,87.54.7.0/24,10.20.30.0/24,10.0.9.0/24,10.42.0.0/16"}
- templates/httpd-configmap.yaml: flat $api_forbidden map replaced by geo $api_src_allow + map $api_reject (public host: 403 unless source IP whitelisted; dedicated API host: exempt, ingress-level whitelist unchanged) [Silviu Panaite - [`5806e00ba`](https://github.com/eea/helm-charts/commit/5806e00ba8de296e49e5e048dd4ef805a6d6c7ad)]

### Version 0.53.0 - 16 December 2026
- Automated release of [eeacms/redmine:6.1.7-1.7](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`d59cc8af7`](https://github.com/eea/helm-charts/commit/d59cc8af734aa987658fb15c583ec3d27bac4908)]

### Version 0.52.0 - 15 December 2026
- Automated release of [eeacms/redmine:6.1.7-1.6](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`c1480646e`](https://github.com/eea/helm-charts/commit/c1480646ebea0772ecdd1e0cd9595353b3eb521a)]

### Version 0.51.26 - 15 December 2026
- redmine default image 6.1.7-1.3 -> 6.1.7-1.5 (ci-runtime frozen-mode build fix, ADR ci-runtime-bundler-lock); appVersion 6.1.7-1.2 -> 6.1.7-1.5; runtime-verified on 02pre rev 239 [Silviu Panaite - [`a034b88d1`](https://github.com/eea/helm-charts/commit/a034b88d1935d5bcaf888261f1189aa7beaf5832)]

### Version 0.51.25 - 14 December 2026
- fix: drawio ingress gate - 'default true' turned an explicit enabled:false into true (default treats false as empty); use the plain value (chart default is true) [Silviu Panaite - [`3d3a44eca`](https://github.com/eea/helm-charts/commit/3d3a44ecae479e3eeae1d377c657fe00ab5fb23f)]

### Version 0.51.24 - 14 December 2026
- httpd probes use static /robots.txt (the / probe follows the login 302 to port 80 and crash-loops when the login_required setting is on); drawio ingress honors drawio.ingress.enabled [Silviu Panaite - [`301588dbf`](https://github.com/eea/helm-charts/commit/301588dbfc61a124326379a4474784f70f202e8a)]

### Version 0.51.23 - 12 December 2026
- addons-sync job hardening: full pod security (999, RO rootfs, caps drop ALL, seccomp), /tmp emptyDir + TMPDIR, PVC pre-migrated to uid 999 [Silviu Panaite - [`d065fc8e9`](https://github.com/eea/helm-charts/commit/d065fc8e9672771d91090f8944d5d0d97ebae57f)]

### Version 0.51.22 - 11 December 2026
- Fix git "could not lock config file /home/redmine/.gitconfig: Read-only file system" on redmine web/jobs/migrate/solidqueue: the image ships /home/redmine empty, so an emptyDir is mounted at /home/redmine, giving git (SCM plugin, recurring tasks) a writable home for its global config. [Silviu Panaite - [`321a3a2fb`](https://github.com/eea/helm-charts/commit/321a3a2fb07f254e803ea3dbce667a7268f6d8f0)]

### Version 0.51.21 - 11 December 2026
- Hotfix for 0.51.20: plugins-init init containers fail when running as uid 999 because cp -a tries to preserve timestamps on the root-owned emptyDir top dir (EPERM). The plugin children are now copied without touching the directory attributes. [Silviu Panaite - [`7c4f8e4a2`](https://github.com/eea/helm-charts/commit/7c4f8e4a231757e6f95af3cb4f678b69d72cf03d)]

### Version 0.51.20 - 11 December 2026
- Pod-security Tier 2/3: read-only root filesystem for drawio and mysqlbackup (runtime dirs as emptyDir); pod-level identity (runAsNonRoot/runAsUser/runAsGroup) for redmine web, jobs, solidqueue and the migrate job; plugins-init init containers now run as redmine (999) instead of root; explicit 443 egress destinations instead of 0.0.0.0/0 - 10.50.7.31 (EEA LLM gateway) plus the Azure AzureActiveDirectory service-tag ranges for Entra ID (SSO login + user/group sync); jobs keep 993 (IMAPS) with the destination to pin when the mail fetcher is configured. [Silviu Panaite - [`1df0850e6`](https://github.com/eea/helm-charts/commit/1df0850e6438cae942081c49f0407cba249181ed)]

### Version 0.51.19 - 11 December 2026
- postfix subchart 3.2.0 -> 3.3.2 (3.3.1: automountServiceAccountToken=false on the postfix pod - the 0.51.18 attempt at this was clobbered by 'helm dependencies update' in the release script; 3.3.2: mailtrap service split + enabled gate, defaults keep current behavior) [Silviu Panaite - [`f7b5d2615`](https://github.com/eea/helm-charts/commit/f7b5d26153929201c1ba66b9cca1ba9ae4c86f2e)]

### Version 0.51.18 - 11 December 2026
- pod security hardening: automountServiceAccountToken=false on all workloads; pod-level securityContext (runAs identity + fsGroup) for nginx/drawio/memcached/mysqlbackup/mysql; the pod SC was rendered under the invalid field name podSecurityContext and silently dropped by the API server, now securityContext [Silviu Panaite - [`14a8a8a93`](https://github.com/eea/helm-charts/commit/14a8a8a93e084e8e53130a89d2a24c2c354533dd)]

### Version 0.51.17 - 11 December 2026
- fix: subPath file mounts fail over the image's configuration.yml symlink (runc: not a directory) - the configuration-seed init container now copies the ConfigMap file to /var/local/redmine/configuration.yml (the existing redmine-local emptyDir the symlink points to); no file mounts in the main containers [Silviu Panaite - [`bc74ba5cd`](https://github.com/eea/helm-charts/commit/bc74ba5cd7537551cc0d0f57d720f71317f8ce05)]

### Version 0.51.16 - 11 December 2026
- fix: ConfigMap volumes are mounted read-only, so the entrypoint's in-place SMTP rewrite of configuration.yml crashed (Read-only file system) - a configuration-seed init container now copies the ConfigMap file into an emptyDir and the emptyDir file is mounted at /usr/src/redmine/config/configuration.yml in the web and jobs workloads [Silviu Panaite - [`395c46108`](https://github.com/eea/helm-charts/commit/395c461081482619a77d517dd9e0025789a07a6b)]

### Version 0.51.15 - 11 December 2026
- fix: drop the cipher ConfigMap mount from the pre-upgrade migrate job (helm hooks run before the main manifest creates the ConfigMap, so the hook pod could never mount it; db:migrate/assets precompile do not touch the encrypted columns) - web and jobs workloads keep the mount [Silviu Panaite - [`7bc97f144`](https://github.com/eea/helm-charts/commit/7bc97f144ada3df7c9c01ed99082b8b063b338f7)]

### Version 0.51.14 - 11 December 2026
- feat: optional database cipher key (redmine.databaseCipherKey) - configuration.yml ConfigMap with database_cipher_key, subPath-mounted over the image symlink in web/jobs/migrate workloads; empty = no-op [Silviu Panaite - [`ecd404f9b`](https://github.com/eea/helm-charts/commit/ecd404f9b205858fc7db712b5ea42163b52db967)]

### Version 0.51.13 - 11 December 2026
- docs: correct 0.51.12 changelog (image 6.1.7-1.3 bakes the same plugin set as 6.1.7-1.2; pro plugins are served from the plugins PVC, not from the image) [Silviu Panaite - [`0c04435e7`](https://github.com/eea/helm-charts/commit/0c04435e7e0493eaa3b920195bbe3255bc610345)]

### Version 0.51.12 - 11 December 2026
- redmine default image 6.1.7-1.2 -> 6.1.7-1.3 (multi-stage build, build toolchain purged; trivy C+H 232 -> 183, 0 regressions; baked plugin set unchanged from 6.1.7-1.2 — pro plugins continue to be served from the plugins PVC; runtime-verified on 02pre rev 222) [Silviu Panaite - [`21cc0a177`](https://github.com/eea/helm-charts/commit/21cc0a17763d9c8a7e78d106c325b3ff8844b4d8)]

### Version 0.51.11 - 11 December 2026
- security posture: bake desired image defaults (redmine 6.1.7-1.2), memcached 1.6.31-alpine -> 1.6.46-alpine (trivy 0C/0H, was 2C/21H), drawio switched to upstream jgraph/drawio:32.8.3 (trivy 0C/0H, was 0C/19H; identical runtime user 1001/999, verified drop-in on 02pre) [Silviu Panaite - [`0be6698c4`](https://github.com/eea/helm-charts/commit/0be6698c4c0cf33bb1c55c7c3e639b669a9282ed)]

### Version 0.51.10 - 11 December 2026
- API guard: exempt browser UI .json endpoints from the public-host 403 (helpdesk widget load_form.json; redmine_contacts deals board drag & drop); the API itself remains internal-only [Silviu Panaite - [`d04d42352`](https://github.com/eea/helm-charts/commit/d04d423520073ed23ca8ae94b34fdfce6c495607)]

### Version 0.51.9 - 11 December 2026
- API guard hardened: on the public UI host every .json/.xml request now gets 403, with or without an API key; the API (*.json/*.xml) is served only on the dedicated internal API host [Silviu Panaite - [`3fc8f889c`](https://github.com/eea/helm-charts/commit/3fc8f889c3c8479aedd89b80314f7912d9658cdf)]

### Version 0.51.8 - 11 December 2026
- Key-based API moves to a dedicated internal-only entry point (ingress.api: own host + whitelist-source-range; nginx returns 403 for key-based API on the public host; public web UI reachable from the internet); netpol fix: redmine pods regain egress to same-namespace and DNS (0.51.7 regression broke redmine->mysql/DNS) [Silviu Panaite - [`c2854fb24`](https://github.com/eea/helm-charts/commit/c2854fb24212e9856f3feceb970c4862a704081f)]

### Version 0.51.7 - 11 December 2026
- netpol: redmine web pods only accept ingress from nginx pods (was any same-namespace pod); direct pod-to-redmine:3000 now blocked in taskman: 0.51.7 [Silviu Panaite - [`6809f15d2`](https://github.com/eea/helm-charts/commit/6809f15d29316c5e7064668ced3e6a2b54d952ec)]

### Version 0.51.6 - 10 December 2026
- Read-only root filesystem for Redmine workloads (emptyDirs + readOnlyRootFilesystem), pre-upgrade migrate job, netpol fix: allow ingress controller to nginx on container port 8080 (port 80 dropped ingress traffic) in taskman: 0.51.6 [Silviu Panaite - [`b31af5576`](https://github.com/eea/helm-charts/commit/b31af557603b83cb5258aed172aed1efd7afd855)]

### Version 0.51.5 - 10 December 2026
- nginx non-root image fix: eeacms/nginx-unprivileged:1.31.11-alpine (nginxinc repo is abandoned, no 1.31 tags) + pod fsGroup 101 for emptyDir writability [Silviu Panaite - [`087a9ebce`](https://github.com/eea/helm-charts/commit/087a9ebce75f3439f0fc286d5f4c2356fa95f18d)]

### Version 0.51.4 - 10 December 2026
- Non-root enforcement: nginx (nginxinc/nginx-unprivileged on 8080), drawio, memcached, mysqlbackup — pinned uids, drop ALL, seccomp, added missing securityContext rendering [Silviu Panaite - [`5d4b3c4ad`](https://github.com/eea/helm-charts/commit/5d4b3c4ade4de06209e750aeec6571ce20b185a1)]

### Version 0.51.3 - 10 December 2026
- nginx 1.31.10→1.31.11 (latest stable), mysql 8.4.8→8.4.13 (latest 8.4 LTS) [Silviu Panaite - [`77f424f8c`](https://github.com/eea/helm-charts/commit/77f424f8cca615a608cd873c779765f316b9d55c)]

### Version 0.51.2 - 10 December 2026
- Fix addon-sync init overlay in redmineJobs and solidqueue templates (timestamp-gated, matching statefulset/migrate-job) so uid-999 entrypoint can remove local plugin copies [Silviu Panaite - [`3a0b2b619`](https://github.com/eea/helm-charts/commit/3a0b2b619b8d3758e1f8fcf154a8fc4d4cbb044c)]

### Version 0.51.1 - 10 December 2026
- eeacms/redmine:6.1.7-1.1 with fixed non-root plugin ownership (chown plugins/theme_overrides/config for addon-sync) [Silviu Panaite - [`39676981f`](https://github.com/eea/helm-charts/commit/39676981f9f0a9f47bf195a5dd600cffe3018b4f)]

### Version 0.51.0 - 10 December 2026
- eeacms/redmine:6.1.7-1.0 with non-root runtime (uid 999, drop ALL caps, fsGroup 999) [Silviu Panaite - [`d2564f97d`](https://github.com/eea/helm-charts/commit/d2564f97df472d00996e71f4ad154232a8085a1b)]

### Version 0.50.4 - 09 December 2026
- Specify the list of paths for widget [valentinab25 - [`e75adb841`](https://github.com/eea/helm-charts/commit/e75adb841c6c4c633b6d696c497e152a4172e85b)]

### Version 0.50.3 - 09 December 2026
- Remove gifs to reduce helm chart size [valentinab25 - [`0331ff296`](https://github.com/eea/helm-charts/commit/0331ff296a60398f724d48c672a723c05c26ea1b)]

### Version 0.50.2 - 09 December 2026
- Add default whitelist, fix netsecpol, add widget exception ingress [valentinab25 - [`bcd8494ab`](https://github.com/eea/helm-charts/commit/bcd8494abac1e2dcf02492844859a09d09799248)]

### Version 0.50.0 - 27 October 2026
- Bump redmineJobs memory to 2Gi/4Gi after OOM (Refs [#308735](https://taskman.eionet.europa.eu/issues/308735)) [Silviu - [`517fe9054`](https://github.com/eea/helm-charts/commit/517fe9054ff89ee80625237072c8f94d34ec9f5e)]

### Version 0.49.0 - 26 October 2026
- Automated release of [eeacms/redmine:6.1.5-1.11](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`bf7f8e8f5`](https://github.com/eea/helm-charts/commit/bf7f8e8f5f074726d0244a172e5f943d3ef1aa6d)]

### Version 0.48.0 - 15 October 2026
- Addons sync hook: PROPFIND share probe, incremental downloads, outage skip policy (Refs [#306861](https://taskman.eionet.europa.eu/issues/306861)) [Silviu - [`7de7d6f13`](https://github.com/eea/helm-charts/commit/7de7d6f13edb9a77818c15ff2eaed13053f8d368)]

### Version 0.47.0 - 15 October 2026
- Automated release of [eeacms/redmine:6.1.5-1.10](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`0b81d4509`](https://github.com/eea/helm-charts/commit/0b81d450956f27d88a9e1c4ef9dc39da84c257c4)]

### Version 0.46.0 - 07 October 2026
- Automated release of [eeacms/redmine:6.1.5-1.9](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`4ed7b904`](https://github.com/eea/helm-charts/commit/4ed7b904a647b2d72ee68c92b568d36aaafd6282)]

### Version 0.45.0 - 07 October 2026
- Automated release of [eeacms/redmine:6.1.5-1.8](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`a271152e`](https://github.com/eea/helm-charts/commit/a271152e0eeefcb3eff5a0b0904744afac64895f)]

### Version 0.44.0 - 07 October 2026
- Automated release of [eeacms/redmine:6.1.5-1.7](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`81402922`](https://github.com/eea/helm-charts/commit/81402922c69a9509191c8ac9883ff7037f2d25d6)]

### Version 0.43.0 - 07 October 2026
- Automated release of [eeacms/redmine:6.1.5-1.6](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`e2d49da7`](https://github.com/eea/helm-charts/commit/e2d49da72a0bef9af2f41de930540768b5cda2e1)]

### Version 0.42.0 - 07 October 2026
- Automated release of [eeacms/redmine:6.1.5-1.5](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`771275eb`](https://github.com/eea/helm-charts/commit/771275eba7c651a8588e5a6f9750a9bfb693b5a2)]

### Version 0.41.0 - 07 October 2026
- Automated release of [eeacms/redmine:6.1.5-1.3](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`2142f946`](https://github.com/eea/helm-charts/commit/2142f946376483fdcd5da3eeee30d34940e7396c)]

### Version 0.40.1 - 07 October 2026
- remove duplicate netsecpols [valentinab25 - [`dc9d845f`](https://github.com/eea/helm-charts/commit/dc9d845f724008775af3b1905deead933d973587)]

### Version 0.40.0 - 06 October 2026
- Automated release of [eeacms/redmine:6.1.5-1.2](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`7f2e4125`](https://github.com/eea/helm-charts/commit/7f2e412526f6f5fcbe32dd4e6df7a155b6a2e5b5)]

### Version 0.39.0 - 06 October 2026
- Automated release of [eeacms/redmine:6.1.5-1.1](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`dfbbb869`](https://github.com/eea/helm-charts/commit/dfbbb869f28aef138b6874cd9cb682f769f48497)]

### Version 0.38.0 - 06 October 2026
- Automated release of [eeacms/redmine:6.1.5-1.0](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`b21102c5`](https://github.com/eea/helm-charts/commit/b21102c588c94b52a6107da9e7f201bd8c2324af)]

### Version 0.37.0 - 14 September 2026
- Automated release of [eeacms/redmine:6.1.3-1.2](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`0966ae25`](https://github.com/eea/helm-charts/commit/0966ae2528db9fa5e098e58e018f5aaaa27fc48f)]

### Version 0.36.0 - 30 July 2026
- Automated release of [eeacms/redmine:6.1.3-1.1](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`1f26d482`](https://github.com/eea/helm-charts/commit/1f26d482508f40ac01789b71f95050685b99e05e)]

### Version 0.35.0 - 29 July 2026
- Automated release of [eeacms/redmine:6.1.3-1.0](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`e31d7855`](https://github.com/eea/helm-charts/commit/e31d7855f67404185dd2caff375996b7643a9863)]

### Version 0.34.0 - 27 July 2026
- Automated release of [eeacms/redmine:6.1.2-1.56](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`8be591a3`](https://github.com/eea/helm-charts/commit/8be591a35f69617d9ea3eafa049809258475eb08)]

### Version 0.33.0 - 16 July 2026
- Automated release of [eeacms/redmine:6.1.2-1.55](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`11b9a43f`](https://github.com/eea/helm-charts/commit/11b9a43ffe2c7c7976fe1fc842639b5523a72c7e)]

### Version 0.32.0 - 14 July 2026
- Automated release of [eeacms/redmine:6.1.2-1.54](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`26f156c1`](https://github.com/eea/helm-charts/commit/26f156c19437576128535455b75705d38149118a)]

### Version 0.31.0 - 13 July 2026
- Automated release of [eeacms/redmine:6.1.2-1.53](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`e63fafda`](https://github.com/eea/helm-charts/commit/e63fafdada094a172465fe19a5565c3cf9d5b6ac)]

### Version 0.30.0 - 02 July 2026
- Automated release of [eeacms/redmine:6.1.2-1.52](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`a094a348`](https://github.com/eea/helm-charts/commit/a094a3487f27f4bab9ed0076ba9416d9433e10be)]

### Version 0.29.0 - 29 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.51](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`9ff43c57`](https://github.com/eea/helm-charts/commit/9ff43c57bbf17369386f2ad6aa223af8a76ae7d4)]

### Version 0.28.0 - 26 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.50](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`83decedd`](https://github.com/eea/helm-charts/commit/83deceddf720360f337c7706d61c8e3d40457805)]

### Version 0.27.0 - 16 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.49](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`1d93e4b5`](https://github.com/eea/helm-charts/commit/1d93e4b5d0b22bea918c16a81b554339121b6dcf)]

### Version 0.26.0 - 15 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.48](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`77fb7d68`](https://github.com/eea/helm-charts/commit/77fb7d68fe1855540e846f5744de9a6936dc07e0)]

### Version 0.25.0 - 15 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.47](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`1d4c7012`](https://github.com/eea/helm-charts/commit/1d4c7012e99e996b6ff34d9ab0c61200e00aefdc)]

### Version 0.24.0 - 12 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.46](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`b99da24f`](https://github.com/eea/helm-charts/commit/b99da24f84561d13ea056fa40789d174dc9c9c7b)]

### Version 0.23.0 - 11 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.45](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`98886892`](https://github.com/eea/helm-charts/commit/9888689257190185991e9bf54ed86f27f3159d99)]

### Version 0.22.0 - 11 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.44](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`f5ec7164`](https://github.com/eea/helm-charts/commit/f5ec71647df81700448e191df12b28d178f1accd)]

### Version 0.21.0 - 11 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.43](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`674ca487`](https://github.com/eea/helm-charts/commit/674ca487c93716862e39a2284902f57df23d4350)]

### Version 0.20.0 - 10 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.42](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`205437ea`](https://github.com/eea/helm-charts/commit/205437ea29b29f22078b72828ff39dd0a5f75a14)]

### Version 0.19.0 - 03 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.41](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`4d923f2d`](https://github.com/eea/helm-charts/commit/4d923f2d9b658f1bc4a00deffec20dbd4a20c06d)]

### Version 0.18.0 - 03 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.40](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`f8a3be0e`](https://github.com/eea/helm-charts/commit/f8a3be0e1dbb86734c993505869df25ff0cfcb56)]

### Version 0.17.0 - 03 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.39](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`54840ba8`](https://github.com/eea/helm-charts/commit/54840ba85ce1176da9e5d029b8375fc16a50928f)]

### Version 0.16.1 - 03 June 2026
- Upgrade nginx to 1.31.1, fix netsecpol [valentinab25 - [`823d750a`](https://github.com/eea/helm-charts/commit/823d750a4082d64bc963f71c3e5f2d1a6184f83c)]

### Version 0.16.0 - 02 June 2026
- Automated release of [eeacms/redmine:6.1.2-1.38](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`e2be8a88`](https://github.com/eea/helm-charts/commit/e2be8a882d35fed30ad89ddeb4eabe3967cb2d4d)]

### Unreleased
- Runtime patch operations note: when `runtime-compat-config` ConfigMap is mounted to `/usr/src/redmine/config/initializers/runtime_compat.rb` using `subPath`, container image updates do not change effective runtime patch code.
  - To roll out runtime patch changes in this mode: update ConfigMap data first, then restart/rollout Redmine deployment.
- Added runtime toggle guidance for activity endpoint patch:
  - `TASKMAN_PATCH_ACTIVITY_AUTHOR_PRELOAD` (default enabled in `runtime_compat.rb`)
  - Intended to reduce author-related N+1 on `/projects/:identifier/activity`.

### Version 0.15.1 - 31 March 2026
- Add ratelimiting configuration [valentinab25 - [`2ea970bf`](https://github.com/eea/helm-charts/commit/2ea970bf17fb5fb6dd27c395cb524b3277b03542)]

### Version 0.14.0 - 12 February 2026
- Automated release of [eeacms/redmine:5.1-1.33](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`c8e1ca7d`](https://github.com/eea/helm-charts/commit/c8e1ca7d0a756fcb49062c4f820577c88848d477)]

### Version 0.13.0 - 11 February 2026
- Automated release of [eeacms/redmine:5.1-1.32](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`953ef63b`](https://github.com/eea/helm-charts/commit/953ef63be383349ccd362e039973437b5d6bb7c2)]

### Version 0.12.0 - 11 February 2026
- Automated release of [eeacms/redmine:5.1-1.31](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`06331973`](https://github.com/eea/helm-charts/commit/06331973051b99948e4b40f332b60c6172b23528)]

### Version 0.11.0 - 09 February 2026
- Automated release of [eeacms/redmine:5.1-1.30](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`d95dd908`](https://github.com/eea/helm-charts/commit/d95dd9085bad46146c0f51f2db06a9f42c8eeb99)]

### Version 0.10.0 - 27 January 2026
- Automated release of [eeacms/redmine:5.1-1.29](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`6639c5f3`](https://github.com/eea/helm-charts/commit/6639c5f344357fc83e029dc3e6d26523c650186e)]

### Version 0.9.0 - 26 January 2026
- Automated release of [eeacms/redmine:5.1-1.28](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`24aec4f8`](https://github.com/eea/helm-charts/commit/24aec4f887678fa540a5733cb409e4d5dd6d40bb)]

### Version 0.8.0 - 26 January 2026
- Automated release of [eeacms/redmine:5.1-1.27](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`8430aed1`](https://github.com/eea/helm-charts/commit/8430aed146b546374d105762c21d71d07ac20803)]

### Version 0.7.1 - 18 December 2025
- Release of dependent chart postfix:3.2.0 [EEA Jenkins - [`f97d4ded`](https://github.com/eea/helm-charts/commit/f97d4ded4c40904d43ee121906178714025899f7)]

### Version 0.7.0 - 18 December 2025
- Automated release of [eeacms/redmine:5.1-1.26](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`a7c0cb07`](https://github.com/eea/helm-charts/commit/a7c0cb074b1ecfcf7b0825e939c8fa99310fcefa)]

### Version 0.6.2 - 18 December 2025
- Remove % from nginx config map [EEA Jenkins - [`7824dda6`](https://github.com/eea/helm-charts/commit/7824dda6bf3bf85f74b142a3e60092848068e824)]

### Version 0.6.1 - 17 December 2025
- Fix webserver healthchecks [EEA Jenkins - [`a92c24a1`](https://github.com/eea/helm-charts/commit/a92c24a1c70d14801fd42dac5e4f2a0e37a77e81)]

### Version 0.6.0 - 16 December 2025
- Automated release of [eeacms/redmine:5.1-1.25](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`dae02d42`](https://github.com/eea/helm-charts/commit/dae02d42a839563c15a9ffff656da4958e971004)]

### Version 0.5.0 - 16 December 2025
- Automated release of [eeacms/redmine:5.1-1.24](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`ab7fae53`](https://github.com/eea/helm-charts/commit/ab7fae53002efaf857f75a10ee4df02ece505685)]

### Version 0.4.0 - 13 November 2025
- Automated release of [eeacms/redmine:5.1-1.23](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`cf16a29c`](https://github.com/eea/helm-charts/commit/cf16a29c972383b7e35d4e13363ebd4c46f1a3e5)]

### Version 0.3.11 - 13 October 2025
- add nginx static cache [Silviu - [`7ecc7ba3`](https://github.com/eea/helm-charts/commit/7ecc7ba31e812360c1beb47f8d9bbc18321f57d5)]

### Version 0.3.10 - 10 October 2025
- MySQL configuration update [Silviu - [`2f7f2ed5`](https://github.com/eea/helm-charts/commit/2f7f2ed5ebab4671f8ae88e39682af49100913c4)]

### Version 0.3.9 - 15 September 2025
- switch to nginx from apache [Silviu - [`27a7f8b9`](https://github.com/eea/helm-charts/commit/27a7f8b91db8b6baea29d937246b506056927173)]

### Version 0.3.8 - 26 August 2025
- Fix ingress path type [valentinab25 - [`f9061efb`](https://github.com/eea/helm-charts/commit/f9061efba86b964b67465bbc7a95c92b11cd59d1)]

### Version 0.3.7 - 26 August 2025
- Add widget ingress rate limiting [valentinab25 - [`f9739612`](https://github.com/eea/helm-charts/commit/f97396124e922ab6c841e4787eb31c1ed8426f4f)]

### Version 0.3.6 - 25 August 2025
- Upgrade postfix chart, allow custom vars on postfix [valentinab25 - [`f99625b5`](https://github.com/eea/helm-charts/commit/f99625b5e488cd742c1d7be09315f5121c035743)]

### Version 0.3.5 - 25 August 2025
- Release of dependent chart postfix:3.1.0 [EEA Jenkins - [`c160dd82`](https://github.com/eea/helm-charts/commit/c160dd822b0f3638f0e4e920fea09aedf0a9509e)]

### Version 0.3.4 - 25 August 2025
- Add colation variable [valentinab25 - [`b23f30f9`](https://github.com/eea/helm-charts/commit/b23f30f9a4d0a40c89cc6fcbde7e3d14cd00a31b)]

### Version 0.3.3 - 25 August 2025
- Set last version of postfix [valentinab25 - [`d3445e0a`](https://github.com/eea/helm-charts/commit/d3445e0a93e71c7b8e1616442d0837e3f4af7021)]

### Version 0.3.2 - 25 August 2025
- Fix default drawio port [valentinab25 - [`2f03c758`](https://github.com/eea/helm-charts/commit/2f03c7588df1a9146fb0294a953c792fb69d0ebc)]

### Version 0.3.1 - 25 August 2025
- small variable name fixes [valentinab25 - [`33bc0802`](https://github.com/eea/helm-charts/commit/33bc08023319fc1200dc23afefcf3e454128e28e)]

### Version 0.3.0 - 18 August 2025
- Automated release of [eeacms/redmine:5.1-1.22](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`c459a21d`](https://github.com/eea/helm-charts/commit/c459a21d40be5cab28c43c99e33effd5485f8b22)]

### Version 0.2.0 - 14 August 2025
- Automated release of [eeacms/redmine:5.1-1.21](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`fddebdd3`](https://github.com/eea/helm-charts/commit/fddebdd3319b1a075452227e56ae999f6a1ffb39)]

### Version 0.1.0 - 14 August 2025
- Automated release of [eeacms/redmine:5.1-1.20](https://github.com/eea/eea.docker.redmine/releases) [EEA Jenkins - [`fea97c79`](https://github.com/eea/helm-charts/commit/fea97c79b9784bd6402b976e30fd8a8de6d196b5)]

### Version 0.0.3 - 14 August 2025
- fix variables [valentinab25 - [`3461b079`](https://github.com/eea/helm-charts/commit/3461b079addf8f39b860509afae6f69434b68a26)]

### Version 0.0.2 - 13 August 2025
- Fix questions [valentinab25 - [`02160c2e`](https://github.com/eea/helm-charts/commit/02160c2e8fc00adcbb703197220d70e16e934162)]

### Version 0.0.1
- First draft
