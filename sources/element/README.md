# Rancher configuration


## Prerequisites

This stack needs 3 public url, open on specified port and a valid certificate, so before installing, you need to make sure:

1. There are 3 new entries in the DNS - element, matrix and matrix-identity that point to the LoadBalancer(element and matrix-identity) and server ( matrix )  you will be using to install the stack
2. For each of the 3 urls, because they will be accessed on https you will need a valid and TRUSTED certificate ( letsencrypt can be used).
3. If you are using letsencrypt for a certificate, you need to ask for a DNS exception for the IPs you are using
4. This firewall accesses must be opened:
   1. element url - TCP 443 and TCP 80 ( if you are using letsencrypt)
   2. matrix-identity  url - TCP 443 and TCP 80 ( if you are using letsencrypt)
   3. matrix -  TCP 443 and TCP 80 ( if you are using letsencrypt) and 3478 ( UDP ) for VOIP and 8448 (HTTPS) for federation with synapse servers older than v1.0


## Let's encrypt certificate generation

1. Add Cert-manager from Jetstack Helm repository, and set up an Issuer or ClusterIssuer.
2. Add the issuer name as an annotation for the ingresses for element, identity and matrix.
3. Declare names for the certificates for element, identity and matrix in the ingresses. The names must differ to avoid conflicts.

## Matrix Stack

### Matrix Stack Parameters

#### Matrix server related parameters
1. Matrix homeserver public FQDN - The public url of matrix, used in federation and under which every user is saved; Is used in Element and Identity containers
2. Matrix.org report stats (yes/no) - Send data to matrix.org: hostname, synapse version & uptime, total_users, total_nonbridged users, total_room_count, daily_active_users, daily_active_rooms, daily_messages and daily_sent_messages.
3. Matrix database user - Matrix postgres database user
4. Matrix database password - Matrix postgres database password
5. Matrix database name - Matrix postgres database name
6. Matrix-Element email sender address - Used to send notifications from stack
7. Matrix-Element email sender name - Used to send notifications from stack
8. Matrix https URL - Matrix https URL
9. Element https URL - Element https URL

#### Element web site related parameters
10. Matrix identity service https URL - Matrix identity service https URL

#### Identity server/LDAP parameters
11. LDAP host - LDAP EIONET host/ip
12. LDAP binddn - The DN for the user to read from LDAP
13. LDAP binddn password - The password for the user to read from LDAP
14. LDAP base DN - LDAP BASE DN to give access to users
15. LDAP port - Access port for LDAP
16. LDAP TLS enabled ( true/false) - LDAP TLS enabled true/false
17. LDAP filter users - Used to filter the users from LDAP with access
18. Identity server JAVA options - Identity server JAVA extra options
19. Synapse appservice-mxisd app HS token - Used to integrate the identity service with matrix server
20. Synapse appservice-mxisd app AS token - Used to integrate the identity service with matrix server

#### Volumes parameters

It is recommended for non-dev installations to use NFS on the Matrix Volume, because it will increase in size with use. All the conversations, including files will be saved on it. 

### Load balancer configuration

#### Balancer rules
| Priority | Access | Protocol | Request Host                               | Port | Path                               | Target                    | Port | Backend |
|----------|--------|----------|--------------------------------------------|------|------------------------------------|---------------------------|------|---------|
| 1        | Public | HTTP     | MATRIX_URL                                 | 80   | /.well-known/acme-challenge        | letsencrypt/letsencrypt   | 80   | None    |
| 2        | Public | HTTP     | RIOT_URL                                   | 80   | /.well-known/acme-challenge        | letsencrypt/letsencrypt   | 80   | None    |
| 3        | Public | HTTP     | IDENTITY_URL                               | 80   | /.well-known/acme-challenge        | letsencrypt/letsencrypt   | 80   | None    |
| 4        | Public | HTTPS    | RIOT_URL                                   | 443  | None                               | matrix-riot/riot          | 80   | None    |
| 5        | Public | HTTPS    | IDENTITY_URL                               | 443  | None                               | matrix-riot/identity      | 8090 | None    |
| 7        | Public | HTTPS    | MATRIX_URL                                 | 443  | /_matrix/client/r0/user_directory/   | matrix-riot/identity      | 8090 | None    |
| 8        | Public | HTTPS    | MATRIX_URL                                 | 443  | /_matrix/identity/                  | matrix-riot/identity      | 8090 | None    |
| 9        | Public | HTTPS    | MATRIX_URL                                  | 443  | /.well-known/matrix/server         | matrix-riot/federation    | 80   | None    |
| 10       | Public | HTTPS    | MATRIX_URL                                  | 443  | None                               | matrix-riot/matrix        | 8008 | None    |
| 11       | Public | HTTPS    | MATRIX_URL                                  | 8448  | None                               | matrix-riot/matrix        | 8008 | None    |

#### Certificates
Add the corresponding certificate from Rancher to the Load Balancer, Default Certificate.

### Scheduling rules
Make sure the scheduller sets the Load Balancer and Matrix containers on the server that has the public IP added in DNS.

The ports that must be accessed are:

* Load Balancer : 80 and 443
* Matrix: 3478 - UDP and TCP (for VOIP between 2 Matrix homeservers).

### Notes
* Starting with version 1.7, we are not using port 8448 for federation, but creating a redirect to the https of the matrix server. Documentation is available: https://github.com/matrix-org/synapse/blob/master/docs/federate.md

## Credentials (v0.3.0+)

All secrets (database passwords, TURN key, mxisd appservice tokens, LDAP
bind password, MTP password) are read from one existing Kubernetes Secret
in the release namespace when `credentials.existingSecret` is set. Nothing
secret is rendered into pod env values or stored in Helm release values.

Create the Secret once, before upgrading:

```
kubectl -n matrix-element create secret generic matrix-credentials \
  --from-literal db-pass='...' \
  --from-literal db-psqlpw='...' \
  --from-literal turnkey='...' \
  --from-literal mxisd-as-token='...' \
  --from-literal mxisd-hs-token='...' \
  --from-literal ldap-binddn-pass='...' \
  --from-literal mtp-pass='...'
```

Then upgrade with:

```
helm upgrade element element-<version>.tgz \
  --set credentials.existingSecret=matrix-credentials \
  -f values.yaml   # without the individual secret values
```

Key mapping (change with `credentials.keys.*` if your Secret uses other names):

| Secret key         | Used by                              |
|--------------------|--------------------------------------|
| `db-pass`          | synapse, mxisd, postgres             |
| `db-psqlpw`        | postgres (superuser)                 |
| `turnkey`          | coturn (`--static-auth-secret`), synapse |
| `mxisd-as-token`   | synapse + mxisd (must match)         |
| `mxisd-hs-token`   | synapse + mxisd (must match)         |
| `ldap-binddn-pass` | mxisd LDAP login                     |
| `mtp-pass`         | postfix MTP relay (postfix.mtpPassExistingSecret) |

Rotation: `kubectl -n matrix-element patch secret matrix-credentials
-p '{"data": {"<key-base64>": "<new-base64>"}}'` (or `kubectl create secret
generic ... --dry-run=client -o yaml | kubectl apply -f -`), then roll the
affected workloads (`kubectl -n matrix-element rollout restart
deploy/matrix deploy/identity deploy/coturn statefulset/db`).

Note: when `credentials.existingSecret` is empty, the individual values
(`db.pass`, `db.psqlpw`, `turnkey`, ...) are rendered as plaintext env -
dev fallback only. The chart defaults for `db.pass`/`db.psqlpw` are
deliberately empty so such a deploy fails visibly instead of booting with a
guessable password.


