# Formance cloudprem Helm chart

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/cloudprem)](https://artifacthub.io/packages/search?repo=cloudprem)
![Version: 6.18.0](https://img.shields.io/badge/Version-6.18.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

Formance control-plane

[Formance Cloudprem](https://docs.formance.com/deployment/cloudprem2/intro) is a platform that allows you to manage your users, organizations and your data plane.

## Requirements

Kubernetes: `>=1.14.0-0`

| Repository | Name | Version |
|------------|------|---------|
| file://../console-v3 | console-v3 | 5.X |
| file://../console | console | 0.X |
| file://../identity | identity | 0.X |
| file://../ledger-ui | ledger-ui | 0.X |
| file://../membership | membership | 3.X |
| file://../portal | portal | 5.X |

> [!IMPORTANT]
> You need to obtain a licence from the Formance team. (See [EE Licence](#ee-licence))

- SSL Certificate (Let's Encrypt or another)
- Public domain according to the certificate authority

## TL;DR

```bash

export YOUR_LICENCE=$YOUR_LICENCE_KEY
export YOUR_CLUSTER_ID=$YOUR_CLUSTER_ID
export BASE_DOMAIN=example.com
export BASE_DOMAIN_WILDCARD_CERTIFICATE=example-com-wildcard-certificate-tls

helm install cloudprem oci://ghcr.io/formancehq/helm/cloudprem \
  --set global.licence.token=$YOUR_LICENCE_KEY \
  --set global.licence.clusterID=$YOUR_CLUSTER_ID \
  --set global.serviceHost=$BASE_DOMAIN \
  --set membership.config.auth.signingKey.existingSecret=membership-signing-key \
  --set membership.config.auth.cryptoKey.existingSecret=membership-crypto-key \
  --set membership.ingress.tls[0].secretName=$BASE_DOMAIN_WILDCARD_CERTIFICATE \
  --set portal.ingress.tls[0].secretName=$BASE_DOMAIN_WILDCARD_CERTIFICATE \
  --set console.ingress.tls[0].secretName=$BASE_DOMAIN_WILDCARD_CERTIFICATE \
  --set dex.ingress.tls[0].secretName=$BASE_DOMAIN_WILDCARD_CERTIFICATE
```

## Membership authentication keys

Cloudprem includes Membership `v2.8.2`. When Membership is enabled, configure
both independent keys before rendering or installing the chart:

```yaml
membership:
  config:
    auth:
      cryptoKey:
        value: "" # Local development only.
        existingSecret: membership-crypto-key
        key: crypto.key
      signingKey:
        value: ""
        existingSecret: membership-signing-key
        key: signing.key
```

Provision the Secret in the release namespace first. `crypto.key` encrypts
cookies and OIDC state; `signing.key` signs JWTs. They must contain different
key material. Alternatively, supply stable local-development files with
`--set-file membership.config.auth.cryptoKey.value=/path/to/crypto.key` and
`--set-file membership.config.auth.signingKey.value=/path/to/key.pem`.
There is no generated or chart-owned key. Empty key configuration and the
legacy crypto value `default` fail rendering.
For the unified Formance chart, prefix this path with `cloudprem.`; Community
Edition and installations with Membership disabled do not require a key.

Roll out the cookie and OIDC-state encryption key in two phases.
For the unified `formance` chart:

1. **Phase 1: `formance` chart `3.9.0`.** It bundles cloudprem `6.6.0` and the
   Membership chart `3.9.0` (Membership `v2.8.0`). Provision the crypto key,
   configure `cloudprem.membership.config.auth.cryptoKey`, upgrade, and verify
   that every Membership replica uses the same Secret reference.
2. **Phase 2: `formance` chart `3.9.1` or later.** Chart `3.9.1` introduces
   Membership `v2.8.2`, which refuses to start without a secure crypto key.
   Upgrade only after you verify phase 1.

When installing this chart directly, phase 1 is cloudprem `6.6.0` and phase 2
is cloudprem `6.6.1` or later. Preserve both keys when upgrading. Keep the old
Secret through the rollback window. Rotating the crypto key invalidates login
cookies and in-flight OIDC state and requires every replica to restart. A
Secret name/key change or inline value change triggers a rollout. An in-place
external Secret content change does not: use a configured Secret reloader or
an explicit rollout restart. `checksum/config` does not cover external Secrets.

For the signing-key upgrade, run the access-token migration and wait for it
to succeed before running `helm upgrade`. After deploying Membership, refresh
downstream JWKS caches and issue new access tokens. See the
[Membership chart guide](../membership/README.md#token-signing) and its
[rollout order](../membership/README.md#token-signing-and-rotation).

## Introduction

This chart bootstraps the components that form the Formance Control Plane, including the optional Identity service. You will additionally need to install the Formance Data Plane composed of a Kubernetes Operator.

In order to deploy the 5 different components, you must have a Kubernetes cluster with an Ingress Controller and valid SSL certificates for the different domains.

Following components need his own database:

- [Dex](https://dexidp.io/) (Authentication)
- Membership (User and Organization Management)

Addtionnaly all components need a public URL that can be accessible through a VPN or a public domain.

The deployment is done via Helm. Make sure you have Helm installed and configured.

You will first have to create a `values.yaml` file to define your values.

> [!TIP]
>By default, a PostgreSQL database is included in this configuration without any data persistence.

In order to do your first deployment you will need to complete the following steps:
- [Complete de minimal profile](#minimal-valuesyaml-profile)
- [Deploy Operator](https://docs.formance.com/operator/Installation)
- [Deploy Stack](#deploy-stack)
- [Init Cloudprem](#init-cloudprem)

## Minimal `values.yaml` profile

> [!IMPORTANT]
> Each certificate must be in the form of `.global.serviceHost` following the example below:
>- Portal: `portal.{{ .Values.global.serviceHost }}`
>- Membership: `membership.{{ .Values.global.serviceHost }}`
>- Dex: `dex.{{ .Values.global.serviceHost }}`

> [!TIP]
> A quick win is to use a wildcard certificate for all the components on `*.{{ .Values.global.serviceHost }}}`.
>Then reference the secret same as the example bellow.

> [!TIP]
> You can use [Cert Manager](https://cert-manager.io/docs/) to manage your certificates.

```yaml
global:
  serviceHost: "example.com"

membership:
  ingress:
    enabled: true
    tls:
      - secretName: example-com-wildcard-certificate-tls
  dex:
    ingress:
      enabled: true
      tls:
        - secretName: example-com-wildcard-certificate-tls

portal:
  ingress:
    enabled: true
    tls:
      - secretName: example-com-wildcard-certificate-tls

```

## Init Cloudprem

### [Install FCTL](https://docs.formance.com/getting-started/fctl-quick-start)

```bash
# Linux amd64, arm64
ARCH="amd64"; curl -L -o fctl.tar.gz "https://github.com/formancehq/stack/releases/download/v2.0.9/fctl_linux-$ARCH.tar.gz" \
&& tar -xvf fctl.tar.gz \
&& sudo mv fctl /usr/local/bin \
&& chmod +x /usr/local/bin/fctl \
&& rm fctl.tar.gz

# MacOS
brew install formancehq/tap/fctl
brew upgrade fctl

## Debian
deb [trusted=yes] https://apt.fury.io/formance/ / > /etc/apt/sources.list
apt update && apt install fctl
```

```bash
fctl version
```

### Login on membership

> [!IMPORTANT]
> According to [Dex default configuration](#dex-configuration), you can login with the following credentials: `admin@formance.com` / `password`.
> You can also define `Google`, `Github`, `Microsoft` as OAuth2 connectors.
> Additional configuration can be found on the [Dex documentation](https://artifacthub.io/packages/helm/dex/dex).

```bash
export BASE_DOMAIN=example.com
fctl -p $user login --membership-uri https://membership.$BASE_DOMAIN/api
```

This will create a new organization and a user.

### (Optional) Add domain for Auto Login

```bash

export EMAIL_DOMAIN_NAME=example.com

fctl cloud organizations list

fctl cloud organizations update ORGANIZATION_ID --domain=$EMAIL_DOMAIN_NAME --default-organization-role=GUEST --default-stack-role=GUEST

fctl cloud organizations list
```

The possible values are GUEST or ADMIN.
This allows to give the rights by default to a user who logs in with an email of domain DOMAIN_NAME.

### Init databases

```sql
insert into membership."regions" (id, base_url, name, creator_id, created_at, production, active) values (
    gen_random_uuid(),
    'https://${BASE_DOMAIN}',
    'default',
    (select id from membership."users" where id = (
        select owner_id from membership."organizations" limit 1
    )),
    now(),
    true,
    true
);
insert into membership."stacks" (name, organization_id, id, region_id, created_at, updated_at, stargate_enabled, client_secret, state, status, expected_status) values (
    'default',
     (select id from membership."organizations" limit 1),
     'sdgsd', -- update if needed, this is your stack id
     (select id from membership."regions" limit 1),
     now(),
     now(),
     false,
     gen_random_uuid(),
     'ACTIVE',
     'READY',
     'READY'
);
```

This query will create the region and a stack associated with your organization in that region.

### Create stack on cluster

After creating your region and your Stack.
You can retrieve your Organization ID and search & replace the value of your organization ID and BASE_URL

> [!IMPORTANT]
> In the Formance CRDs, the stack name has format `<organization ID>-<stack ID>`

```bash
cat <<"EOF" > stack.sh

#!bin/bash

export BASE_DOMAIN_WILDCARD_CERTIFICATE=example-com-wildcard-certificate-tls
export BASE_DOMAIN=example.com
export ORGANIZATION_ID=ylzsigispivc
export STACK_ID=sdgs

cat <<EOF > stack.yaml
---
apiVersion: formance.com/v1beta1
kind: Stack
metadata:
  name: ${ORGANIZATION_ID}-${STACK_ID}
spec:
  debug: true
  dev: true
  versionsFromFile: v2.0
---
apiVersion: formance.com/v1beta1
kind: Gateway
metadata:
  name: ${ORGANIZATION_ID}-${STACK_ID}
spec:
  stack: ${ORGANIZATION_ID}-${STACK_ID}
  ingress:
    host: ${ORGANIZATION_ID}-${STACK_ID}.${BASE_DOMAIN}
    scheme: https
    tls:
      secretName: ${BASE_DOMAIN_WILDCARD_CERTIFICATE}
---
apiVersion: formance.com/v1beta1
kind: Ledger
metadata:
  name: ${ORGANIZATION_ID}-${STACK_ID}
spec:
  stack: ${ORGANIZATION_ID}-${STACK_ID}
---
apiVersion: formance.com/v1beta1
kind: Auth
metadata:
  name: ${ORGANIZATION_ID}-${STACK_ID}
spec:
  stack: ${ORGANIZATION_ID}-${STACK_ID}
  enableScopes: true
  delegatedOIDCServer:
    clientID: stack_${ORGANIZATION_ID}_${STACK_ID}
    clientSecret: changeMe
    issuer: $(echo "https://membership.${BASE_DOMAIN}/api")
EOF

echo "EOF" >> stack.sh && bash stack.sh

kubectl apply -f . /stack.yml
```

Here, we have deployed a basic configuration. Refer to [the Formance operator documentation](https://docs.formance.com/operator/Requirements) for information on possible configurations.

### Access to the portal

```bash
fctl ui
```

## Profiles

See [profiles](./profiles) for more examples.

## Migration

### From v6.4.X To v6.5.0

Portal and Console-v3 move to v4.2.0. Their migration jobs change:

- They migrate the database named in `portal.config.postgresql.auth.database` and `console-v3.config.postgresql.auth.database`, so names other than `portal` and `console` now work.
- A database created beforehand needs neither `CREATEDB` nor `CONNECT` on `postgres`. The jobs only need these privileges to create a missing database, and fail with `Database "<name>" does not exist and this user cannot create it` when they lack them.
- They refuse a database that already holds the other app's migrations, with `Database "<name>" already holds another application's migrations`, before writing anything. See [Recovering from a shared database](#recovering-from-a-shared-database).

The upgrade adds no migration and no setting.

### From v4.X To v6.4.2

#### Portal and Console-v3 databases

Since 4.0.0 (Portal and Console-v3 v2.0.0), each app keeps its sessions in PostgreSQL. The two apps must not share a database: both create a `session` table, with different primary keys, and both record their migrations in the same `drizzle.__drizzle_migrations` table, so the app that migrates second skips some or all of its own migrations:

- Console-v3 first, then Portal: Portal skips all its migrations and runs against Console-v3's `session` table, so login fails with the `on conflict` error below.
- Portal first, then Console-v3: Console-v3 applies only four of its migrations and keeps Portal's `session` table, which does not match its own.

Before 6.4.2, both apps took their database from `global.postgresql.auth.database` (`formance` by default). The charts now default to `portal.config.postgresql.auth.database: portal` and `console-v3.config.postgresql.auth.database: console`. A shared database shows up as a login failing with `Failed query: insert into "session" ... on conflict ("id","organization_id")`.

This only concerns cloudprem installed on its own. The `formance` chart has set `portal` and `console` since its first version, so its installs never shared a database and have nothing to recover.

Up to 6.4.2 (Portal and Console-v3 v4.1.1):

- The migration jobs create the `portal` and `console` databases when they are missing, which needs the `CREATEDB` privilege. Without it, create them beforehand, owned by the application user:

  ```sql
  CREATE DATABASE portal OWNER <user>;
  CREATE DATABASE console OWNER <user>;
  ```

- Keep the names `portal` and `console`: the migration jobs look for a database with these exact names before migrating, whatever `auth.database` says.
- The migration jobs connect to the `postgres` database to check that these databases exist, so the user needs `CONNECT` on it.

#### Recovering from a shared database

If you upgraded from 3.X to 4.0.0 or later with both apps on one database (the default before 6.4.2), you see one of these:

- the migration job fails with `permission denied to create database` (4.0.0 to 6.4.2);
- the migration job succeeds, but login fails with `Failed query: insert into "session" ... on conflict ("id","organization_id")`;
- from 6.5.0 (Portal and Console-v3 v4.2.0), the migration job fails with `Database "<name>" already holds another application's migrations`. It stops before writing anything.

To fix it:

1. Create one database per app, owned by the application user (see above), or let the migration jobs create them if the user has `CREATEDB`.
2. Point each app at its own database. From 6.4.2 this is the default; on earlier versions, set `portal.config.postgresql.auth.database: portal` and `console-v3.config.postgresql.auth.database: console`. Keep `global.postgresql.auth.database` as it is: the other services, Membership included, still use it.
3. Upgrade the release. The migrations run from scratch in the new databases, and users log in again.

Nothing is transferred automatically: if one app worked on the shared database, its users' preferences, favorites and saved filters stay there. To keep them, copy them while that app cannot write, so that nothing saved after the copy is left behind:

1. Upgrade the release with both apps stopped, for example with `--set portal.replicas=0 --set console-v3.replicas=0` (prefix with `cloudprem.` for the unified chart; keep `autoscaling.enabled: false`). The migration jobs create the tables in the new databases, and no pod writes to either database.
2. Copy the data of the working app's tables into its new database. The example copies Console-v3's tables; for Portal, replace the `--table` lines with Portal's tables. The copy stops at the first error and leaves the target untouched:

   ```sh
   set -o pipefail
   # Console-v3 worked: user_preferences, user_favorites, user_saved_filters
   # Portal worked:     user_preferences, notification, notification_user_status
   pg_dump --data-only \
     --table=public.user_preferences \
     --table=public.user_favorites \
     --table=public.user_saved_filters \
     "$SHARED_DB_URL" \
     | psql -v ON_ERROR_STOP=1 --single-transaction "$NEW_DB_URL" \
     && echo "copy OK"
   ```

   Don't copy `session` (its schema differs between the apps) nor the `drizzle` schema. An error about an unknown column means the other app's migrations altered the table in the shared database: copy only the columns the new table has, with `COPY (SELECT <columns> FROM <table>) TO STDOUT` and `COPY <table> (<columns>) FROM STDIN`.
3. Check the copy: for each table, `SELECT count(*)` returns the same number in both databases.
4. Upgrade the release again without the `replicas` overrides.

Once both apps run on their own databases, nothing reads the tables they left in the shared one. Keep them until the upgrade is validated and you no longer need to roll back to the shared database, and until you have copied any data you want to keep. Then you can drop them by running this in the shared database. It works whichever app migrated first:

```sql
BEGIN;
DROP TABLE IF EXISTS public.session;
DROP TABLE IF EXISTS public.user_preferences;
DROP TABLE IF EXISTS public.user_favorites;
DROP TABLE IF EXISTS public.user_saved_filters;
DROP TABLE IF EXISTS public.notification_user_status;
DROP TABLE IF EXISTS public.notification;
DROP SCHEMA IF EXISTS drizzle CASCADE;
COMMIT;
```

These tables hold nothing worth keeping if login never worked after the upgrade: before 4.0.0 (Portal and Console-v3 1.x), favorites and saved filters lived in the browser's local storage and are not imported. Membership and Dex, which use this database by default, create none of these tables: Membership keeps its tables in the `membership` schema, and Dex's tables have other names. Before running the script, check that no other application of yours uses these table names in the `public` schema of that database. Don't drop the shared database itself.

### From v3.X.X To v4.0.0

#### Breaking changes

- Console-V2 is now removed, only Console-V3 is supported.
- Membership oauth client now use Policy Based Access Control (PBAC) by default. See [PBAC documentation](https://docs.formance.com/deployment/cloudprem2/pbac) for more information.

# Membership oauth client configuration changes:
<Insert Docs>

### From v2.X.X To v3.0.0

#### EE Licence

Membership now need a EE licence. You can get a licence from the Formance team. The licence is valid for 1 cluster.
Then configure it through the `global.licence.token` and `global.licence.clusterID` values. See [Licence configuration](#licence-configuration) for more information.

#### RBAC

Membership service contains a behavior-breaking change within the RBAC module.

Before, permissions were managed dynamically on the organization and stack with a *fallback* on the organization resource. (default organization accesses and default stack accesses). Which led to a lot of confusion and inconsistency regarding the user's permissions

The fallback has been removed from the RBAC module and is only used when a new user joins the organization.

#### OAuth clients and cookies

Portal and Console v3 are no longer sharing Oauth clients and cookies. The cookie domain is now set on the app domain. Enabling `console` will set the domain on the parent domain. See #breaking-changes for config changes.

#### Breaking changes

> The structure does not change

- `.global.platform.cookie` has been moved to `.global.platform.console.cookie`
- `.global.platform.portal.cookie` has been removed in favor of `.portal.config.cookie`
  - `.global.platform.portal.cookie.secretKeys.encryptionKey` -> `.portal.config.cookie.secretKeys.secret`
  - `.global.platform.portal.cookie.encryptionKey` -> `.portal.config.cookie.secret`
- `.global.platform.membership.oauthClient` has been moved to `.global.platform.portal.oauth.client` for console backward compatibility but can be different when using console-v3.
- `.console.enabled` -> `.global.platform.console.enabled`
- `.membership.enabled` -> `.global.platform.membership.enabled`
- `.portal.enabled` -> `.global.platform.portal.enabled`

#### Additions

- `global.platform.consoleV3.oauth.client` has been added to manage the new console-v3 oauth client.
- `console-v3.config.cookie` has been added to manage the new console-v3 cookie.

### From v1.0.X To v2.0.X

A global configuration has been introduced to manage values accross different services. To see the detail of the default values, please refer to the [Global Parameters](#global-configuration) section.

Each platform key has beeen moved to `global.platform`

This chart adds several `existingSecret` and `secretKeys` to manage the secret either from configuration or from a secret.

The chart is now divided into 5 charts :
- Portal
- Console
- Membership
- Dex
- Postgresql

#### Breaking changes by service

Labels:
- Each service now depends on the global configuration to manage the labels according to [Kubernetes best recommendations](https://kubernetes.io/docs/concepts/overview/working-with-objects/common-labels/)
  - Each service now has a static `app.kubernetes.io/app` label overridable by with `.<service>.nameOverride`
- By default, if not using the `.<service>.nameOverride`, the `app.kubernetes.io/name` changes and will generate a breaking change in the deployment.
  - To keep the default behavior managed by formance. Make sure if you use the embedded postgresql to `Retain` the related volume. Then you can `helm uninstall <release> --namespace <namespace>` and then `helm install <release> --namespace <namespace>`. (If you change the name of the release, make sure to bind the `postgresql.primary.persistence.existingClaim` accordingly)
  - This change permits Formance to help you debugging any resources created by the chart by using the `app.kubernetes.io/name`, and ``app.kubernetes.io/instance` labels. (then with `kubectl get pods -l app.kubernetes.io/name=console -A` or all the instance `kubectl get pods -l app.kubernetes.io/instance=cloudprem -A`)
 
Global:
- `.serviceAccount` has been removed, use `.<service>.serviceAccount` instead.
- `.commonLabels` has been removed

Console:
-  `.console.membership` has been removed, and is now managed through the `.global.platform.membership.oauthClient`. It's going to be used by all platform services.

Dex:
- `.dex.config` has been moved `.dex.configOverrides` enabled by default with`.dex.createConfigSecretOverrides` allowing templating.

#### Others changes

Console:
-  `.console.config.stargate_url` has been removed, it will be managed for a kubernetes service.
-  `.console.config.feature_disabled` has been removed, it will be managed through `.console.config.additionalEnv.FEATURE_DISABLED`.
-  `.console.config.managed_stack` has been removed, console now manage the stack through portal.
-  `.console.config.database` has been removed, console now manage the session through portal cookie.

-  `.console.config.redirect_url` has been deprecated, it is now templated with `https://console.global.serviceHost`.
-  `.console.config.encryption_key` has been deprecated, it will be managed through `.global.platform.cookie.encryptionKey`.

Membership:
- `.membership.config.url` has been removed, it will be templated through `.global.platform.membership.host` and `.global.platform.membership.scheme`
- `.membership.config.postgresqlUrl` has been deprecated, it will be mangaged through `.global.postgresql.auth`.
- OAuth clients are now managed within the template and disablable with  `.global.platform.enabled`, `.membership.config.fctl`. Additionaly, you can add new client with `.membership.config.additionalOAuthClients`

Dex:

- `.dex.envVars` and `.dex.configOverrides.staticClients.[].secretEnv` can be used together to set static clients secrets.

**Homepage:** <https://formance.com>

## Maintainers

| Name | Email | Url |
| ---- | ------ | --- |
| Formance Team | <support@formance.com> |  |

## Source Code

* <https://github.com/formancehq/helm/tree/main/charts/cloudprem>

## Values

### Global AWS configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.aws.elb | bool | `false` | Enable AWS ELB across all services, appropriate <service>.aws.targertGroup must be set |
| global.aws.iam | bool | `false` | Enable AWS IAM Authentification |
| membership.aws | object | `{"targetGroups":{"grpc":{"ipAddressType":"ipv4","serviceRef":{"name":"{{ include \"core.fullname\" $ }}","port":"{{ .Values.service.ports.grpc.port }}"},"targetGroupARN":"","targetType":"ip"},"http":{"ipAddressType":"ipv4","serviceRef":{"name":"{{ include \"core.fullname\" $ }}","port":"{{ .Values.service.ports.http.port }}"},"targetGroupARN":"","targetType":"ip"}}}` | AWS Membership target groups |
| membership.dex.aws | object | `{"targetGroups":{"dex-http":{"ipAddressType":"ipv4","serviceRef":{"name":"{{ include \"dex.fullname\" .Subcharts.dex }}","port":"{{ .Values.dex.service.ports.http.port }}"},"targetGroupARN":"","targetType":"ip"}}}` | AWS Target Groups |
| portal.aws | object | `{"targetGroups":{"http":{"ipAddressType":"ipv4","serviceRef":{"name":"{{ include \"core.fullname\" $ }}","port":"{{ .Values.service.ports.http.port }}"},"targetGroupARN":"","targetType":"ip"}}}` | AWS Portal target groups |

### Global configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.debug | bool | `false` | Enable debug mode |
| global.monitoring.logs.enabled | bool | `true` | Enable logging |
| global.monitoring.logs.format | string | `"json"` | Format |
| global.monitoring.logs.level | string | `"info"` | Level: Info, Debug, Error |
| global.monitoring.metrics.enabled | bool | `false` | Enable otel metrics |
| global.monitoring.metrics.endpoint | string | `""` | Endpoint |
| global.monitoring.metrics.exporter | string | `"otlp"` | Exporter |
| global.monitoring.metrics.insecure | bool | `true` | Insecure |
| global.monitoring.metrics.mode | string | `"grpc"` | Mode |
| global.monitoring.metrics.port | int | `4317` | Port |
| global.monitoring.traces.batch | bool | `false` | Enable otel batching |
| global.monitoring.traces.enabled | bool | `false` | Enable otel tracing |
| global.monitoring.traces.endpoint | string | `"localhost"` | Endpoint |
| global.monitoring.traces.exporter | string | `"otlp"` | Exporter |
| global.monitoring.traces.insecure | bool | `true` | Insecure |
| global.monitoring.traces.mode | string | `"grpc"` | Mode |
| global.monitoring.traces.port | int | `4317` | Port |
| global.platform.console | object | `{"host":"console.{{ .Values.global.serviceHost }}","oauth":{"client":{"existingSecret":"console-secrets","id":"console","postLogoutRedirectUris":"- {{ tpl (printf \"%s://%s\" .Values.global.platform.console.scheme .Values.global.platform.console.host) $ }}/auth/logout\n","redirectUris":"- {{ tpl (printf \"%s://%s\" .Values.global.platform.console.scheme .Values.global.platform.console.host) $ }}/auth/login\n- {{ tpl (printf \"%s://%s\" .Values.global.platform.console.scheme .Values.global.platform.console.host) $ }}/auth/login-by-org\n","scopes":["accesses","remember_me","keep_refresh_token","on_behalf"],"secret":"","secretKeys":{"secret":"oauth"}}},"scheme":"https"}` | Console |
| global.platform.console.enabled | bool | `false` | Enable the Console for v4 stacks |
| global.platform.console.host | string | `"console.{{ .Values.global.serviceHost }}"` | Public Console host |
| global.platform.console.oauth.client.existingSecret | string | `"console-secrets"` | is the name of the secret |
| global.platform.console.oauth.client.id | string | `"console"` | is the id of the client |
| global.platform.console.oauth.client.secret | string | `""` | is the secret of the client |
| global.platform.console.oauth.client.secretKeys | object | `{"secret":"oauth"}` | is the key contained within the secret |
| global.platform.console.scheme | string | `"https"` | Public Console URL scheme |
| global.platform.consoleV3 | object | `{"host":"console.v3.{{ .Values.global.serviceHost }}","oauth":{"client":{"existingSecret":"","id":"console-v3","postLogoutRedirectUris":"- {{ tpl (printf \"%s://%s\" .Values.global.platform.consoleV3.scheme .Values.global.platform.consoleV3.host) $ }}/auth/logout\n","redirectUris":"- {{ tpl (printf \"%s://%s\" .Values.global.platform.consoleV3.scheme .Values.global.platform.consoleV3.host) $ }}/auth/login\n- {{ tpl (printf \"%s://%s\" .Values.global.platform.consoleV3.scheme .Values.global.platform.consoleV3.host) $ }}/auth/login-by-org\n","scopes":["accesses","remember_me","keep_refresh_token","on_behalf"],"secret":"changeMe2","secretKeys":{"secret":""}}},"scheme":"https"}` | Console V3: EXPERIMENTAL |
| global.platform.consoleV3.enabled | bool | `true` | Enable console-v3 |
| global.platform.consoleV3.host | string | `"console.v3.{{ .Values.global.serviceHost }}"` | is the host for the console |
| global.platform.consoleV3.oauth.client.existingSecret | string | `""` | is the name of the secret |
| global.platform.consoleV3.oauth.client.id | string | `"console-v3"` | is the id of the client |
| global.platform.consoleV3.oauth.client.scopes | list | `["accesses","remember_me","keep_refresh_token","on_behalf"]` | is the name of the secret |
| global.platform.consoleV3.oauth.client.secret | string | `"changeMe2"` | is the secret of the client |
| global.platform.consoleV3.oauth.client.secretKeys | object | `{"secret":""}` | is the key contained within the secret |
| global.platform.consoleV3.scheme | string | `"https"` | is the scheme for the console |
| global.platform.identity.connector.authenticationPolicy | string | `"identity"` | Membership authentication policy applied to the connector. |
| global.platform.identity.connector.id | string | `"identity"` | Identity connector ID. |
| global.platform.identity.connector.name | string | `"Identity"` | Identity connector display name. |
| global.platform.identity.enabled | bool | `false` | Enable the Identity service and its Membership connector. |
| global.platform.identity.host | string | `"identity.{{ .Values.global.serviceHost }}"` | Public Identity host. |
| global.platform.identity.issuerPath | string | `"/api/auth"` | OIDC issuer path exposed by Identity. |
| global.platform.identity.membership.callbackURL | string | `""` | Exact Membership callback URL registered in Identity. |
| global.platform.identity.membership.client.existingSecret | string | `""` | Existing Secret containing the Membership client secret. |
| global.platform.identity.membership.client.id | string | `"membership"` | Membership client ID registered in Identity. |
| global.platform.identity.membership.client.secret | string | `""` | Membership client secret. Prefer existingSecret in production. |
| global.platform.identity.membership.client.secretKeys.secret | string | `""` | Key containing the Membership client secret. |
| global.platform.identity.scheme | string | `"https"` | Public Identity URL scheme. |
| global.platform.ledgerUi | object | `{"host":"ledger.{{ .Values.global.serviceHost }}","oauth":{"client":{"existingSecret":"ledger-ui-secrets","id":"ledger-ui","postLogoutRedirectUris":"- {{ tpl (printf \"%s://%s\" .Values.global.platform.ledgerUi.scheme .Values.global.platform.ledgerUi.host) $ }}/auth/logout\n","redirectUris":"- {{ tpl (printf \"%s://%s\" .Values.global.platform.ledgerUi.scheme .Values.global.platform.ledgerUi.host) $ }}/auth/login\n- {{ tpl (printf \"%s://%s\" .Values.global.platform.ledgerUi.scheme .Values.global.platform.ledgerUi.host) $ }}/auth/login-by-org\n","scopes":["accesses","remember_me","keep_refresh_token","on_behalf"],"secret":"","secretKeys":{"secret":"oauth"}}},"scheme":"https"}` | Ledger UI |
| global.platform.ledgerUi.enabled | bool | `false` | Enable ledger-ui |
| global.platform.ledgerUi.host | string | `"ledger.{{ .Values.global.serviceHost }}"` | is the host for the ledger UI |
| global.platform.ledgerUi.oauth.client.existingSecret | string | `"ledger-ui-secrets"` | is the name of the secret |
| global.platform.ledgerUi.oauth.client.id | string | `"ledger-ui"` | is the id of the client |
| global.platform.ledgerUi.oauth.client.scopes | list | `["accesses","remember_me","keep_refresh_token","on_behalf"]` | are the scopes of the client |
| global.platform.ledgerUi.oauth.client.secret | string | `""` | is the secret of the client |
| global.platform.ledgerUi.oauth.client.secretKeys | object | `{"secret":"oauth"}` | is the key contained within the secret |
| global.platform.ledgerUi.scheme | string | `"https"` | is the scheme for the ledger UI |
| global.platform.membership.admin.allowedCallers | list | `[]` | Allowed admin callers. Each entry requires a namespace name and non-empty podLabels. |
| global.platform.membership.admin.enabled | bool | `false` | Enable the private Membership admin API. Requires an image with serve-admin. |
| global.platform.membership.host | string | `"membership.{{ .Values.global.serviceHost }}"` | is the host for the membership |
| global.platform.membership.relyingParty.host | string | `"dex.{{ .Values.global.serviceHost }}"` | is the host for the membership |
| global.platform.membership.relyingParty.path | string | `""` | is the path for the relying party issuer |
| global.platform.membership.relyingParty.scheme | string | `"https"` | is the scheme for the membership |
| global.platform.membership.scheme | string | `"https"` | is the scheme for the membership |
| global.platform.portal.host | string | `"portal.{{ .Values.global.serviceHost }}"` | is the host for the portal |
| global.platform.portal.oauth.client.id | string | `"portal"` | is the id of the client |
| global.platform.portal.oauth.client.scopes | list | `["accesses","remember_me","keep_refresh_token","on_behalf"]` | is the name of the secret |
| global.platform.portal.oauth.client.secret | string | `"changeMe1"` | is the secret of the client |
| global.platform.portal.oauth.client.secretKeys | object | `{"secret":""}` | is the key contained within the secret |
| global.platform.portal.scheme | string | `"https"` | is the scheme for the portal |
| global.postgresql.additionalArgs | string | `"sslmode=disable"` | Additional arguments for PostgreSQL Connection URI |
| global.postgresql.auth.database | string | `"formance"` | Name for a custom database to create (overrides `auth.database`) |
| global.postgresql.auth.existingSecret | string | `""` | Name of existing secret to use for PostgreSQL credentials (overrides `auth.existingSecret`). |
| global.postgresql.auth.password | string | `"formance"` | Password for the "postgres" admin user (overrides `auth.postgresPassword`) |
| global.postgresql.auth.postgresPassword | string | `"formance"` | Password for the custom user to create (overrides `auth.password`) |
| global.postgresql.auth.secretKeys.adminPasswordKey | string | `""` | Name of key in existing secret to use for PostgreSQL credentials (overrides `auth.secretKeys.adminPasswordKey`). Only used when `global.postgresql.auth.existingSecret` is set. |
| global.postgresql.auth.secretKeys.userPasswordKey | string | `""` | Name of key in existing secret to use for PostgreSQL credentials (overrides `auth.secretKeys.userPasswordKey`). Only used when `global.postgresql.auth.existingSecret` is set. |
| global.postgresql.auth.username | string | `"formance"` | Name for a custom user to create (overrides `auth.username`) |
| global.postgresql.host | string | `""` | Host for PostgreSQL (overrides included postgreql `host`) |
| global.postgresql.service.ports.postgresql | int | `5432` | PostgreSQL service port (overrides `service.ports.postgresql`) |
| global.serviceHost | string | `""` | is the base domain for portal and console |
| membership.config.migration.enabled | bool | `true` | Enable migration job |

### Licence configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.licence.clusterID | string | `""` | Obtain your licence cluster id with `kubectl get ns kube-system -o jsonpath='{.metadata.uid}'` |
| global.licence.existingSecret | string | `""` | Licence Client Token as a secret |
| global.licence.issuer | string | `"https://license.formance.cloud/keys"` | Licence Environment  |
| global.licence.secretKeys.token | string | `""` | Key in existing secret to use for Licence Client Token |
| global.licence.token | string | `""` | Licence Client Token delivered by contacting [Formance](https://formance.com) |

### Global Nats configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.nats.enabled | bool | `false` | Enable NATS |
| global.nats.url | string | `""` | URL for NATS |

### Stargate configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.platform.stargate.enabled | bool | `false` | if enabled, the stackApiUrl is not required It will be templated with `{{ printf "http://%s-%s:8080/#{organizationId}/#{stackId}/api" .Release.Name "stargate" -}}` |
| global.platform.stargate.stackApiUrl | string | `""` | if stargate is disabled, the stackApiUrl is defaulted to the `http://gateway.#{organizationId}-#{stackId}.svc:8080/api` To allow external access sets the stackApiUrl to an external url |

### Console configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| console.config.authenticationEnabled | string | `"1"` | Toggle OAuth/DB sessions on the app. `"1"` = stack mode (default): the app uses Membership/OAuth and reaches the stack API through API_STACK_URL. `"0"` = micro-stack / auth-less mode: the app skips OAuth and reads API_STACK_URL directly. |
| console.config.postgresqlUrl | string | `""` | PostgreSQL connection URL override (if not set, will be generated from global.postgresql) |
| console-v3.config.postgresql.auth.database | string | `"console"` | Database for Console-v3 (overrides `global.postgresql.auth.database`). Console-v3 and Portal must not share a database: both create a `session` table, with different primary keys. The migration job creates this database when it is missing, which needs the `CREATEDB` privilege; without it, create the database beforehand. With images v4.1.1 and earlier, keep the name `console`: the migration job only creates and checks a database with that exact name. |
| console-v3.config.postgresqlUrl | string | `""` | PostgreSQL connection URL override (if not set, will be generated from global.postgresql) |

### Migration configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| console.config.migration.enabled | bool | `true` | Enable migration job with a separated user |
| console-v3.config.migration.enabled | bool | `true` | Enable migration job with a separated user |
| ledger-ui.config.migration.enabled | bool | `true` | Enable migration job with a separated user |
| portal.config.migration.enabled | bool | `true` | Enable migration job with a separated user |

### Publisher configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| console.config.publisher.clientID | string | `"console"` | NATS client ID |
| console.config.publisher.topicMapping | string | `"console"` | NATS topic mapping |
| console-v3.config.publisher.clientID | string | `"console-v3"` | NATS client ID |
| console-v3.config.publisher.topicMapping | string | `"console-v3"` | NATS topic mapping |
| ledger-ui.config.publisher.clientID | string | `"ledger-ui"` | NATS client ID |
| ledger-ui.config.publisher.topicMapping | string | `"ledger-ui"` | NATS topic mapping |
| portal.config.publisher.clientID | string | `"portal"` | NATS client ID |
| portal.config.publisher.topicMapping | string | `"portal"` | NATS topic mapping |

### Console Feature

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| console.feature.migrationHooks | bool | `true` | Run migration in a hook |

### Postgresql configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| console.postgresql.enabled | bool | `false` | Enable postgresql |
| console-v3.postgresql.enabled | bool | `false` | Enable postgresql |
| ledger-ui.postgresql.enabled | bool | `false` | Enable postgresql |
| membership.postgresql.enabled | bool | `true` | Enable postgresql |
| portal.postgresql.enabled | bool | `false` | Enable postgresql |

### Membership Feature

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| console-v3.feature.migrationHooks | bool | `false` | Run migration in a hook |
| membership.feature.disableEvents | bool | `true` | Membership feature disable events |
| membership.feature.managedStacks | bool | `true` | Membership feature managed stacks |
| membership.feature.migrationHooks | bool | `false` | Run migration in a hook |
| portal.feature.migrationHooks | bool | `false` | Run migration in a hook |

### Ledger UI configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| ledger-ui.config.authenticationEnabled | string | `"1"` | Toggle OAuth/DB sessions on the app. `"1"` = stack mode (default): the app uses Membership/OAuth and reaches the ledger API through API_STACK_URL. `"0"` = micro-stack / auth-less mode: the app skips OAuth and reads LEDGER_API_URL directly. |
| ledger-ui.config.postgresqlUrl | string | `""` | PostgreSQL connection URL override (if not set, will be generated from global.postgresql) |

### Ledger UI Feature

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| ledger-ui.feature.migrationHooks | bool | `true` | Run migration in a hook |

### Dex configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| membership.dex.configOverrides | object | `{"enablePasswordDB":true,"oauth2":{"responseTypes":["code","token","id_token"],"skipApprovalScreen":true},"staticPasswords":[{"email":"admin@formance.com","hash":"$2a$10$2b2cU8CPhOTaGrs1HRQuAueS7JTT5ZHsHSzYiFPm1leZck7Mc8T4W","role":"USER","userID":"08a8684b-db88-4b73-90a9-3cd1661f5466","username":"admin"}],"storage":{"type":"postgres"}}` | Config override allow template function. Database is setup on the chart global, make sure that user/password when using kubernetes secret |
| membership.dex.configOverrides.enablePasswordDB | bool | `true` | enable password db |
| membership.dex.configOverrides.oauth2.responseTypes | list | `["code","token","id_token"]` | oauth2 response types |
| membership.dex.configOverrides.oauth2.skipApprovalScreen | bool | `true` | oauth2 skip approval screen |
| membership.dex.configOverrides.staticPasswords[0] | object | `{"email":"admin@formance.com","hash":"$2a$10$2b2cU8CPhOTaGrs1HRQuAueS7JTT5ZHsHSzYiFPm1leZck7Mc8T4W","role":"USER","userID":"08a8684b-db88-4b73-90a9-3cd1661f5466","username":"admin"}` | static passwords email |
| membership.dex.configOverrides.staticPasswords[0].hash | string | `"$2a$10$2b2cU8CPhOTaGrs1HRQuAueS7JTT5ZHsHSzYiFPm1leZck7Mc8T4W"` | static passwords hash |
| membership.dex.configOverrides.staticPasswords[0].userID | string | `"08a8684b-db88-4b73-90a9-3cd1661f5466"` | static passwords user id |
| membership.dex.configOverrides.staticPasswords[0].username | string | `"admin"` | static passwords username |
| membership.dex.configSecret.create | bool | `false` | Dex config secret create Default secret provided by the dex chart |
| membership.dex.configSecret.createConfigSecretOverrides | bool | `true` | Dex config secret create config secret overrides Enable secret config overrides provided by the cloudprem chart |
| membership.dex.configSecret.name | string | `"membership-dex-config"` | Dex config secret name |
| membership.dex.enabled | bool | `true` | Enable dex |
| membership.dex.envVars | list | `[]` | Dex additional environment variables |
| membership.dex.image.pullPolicy | string | `"IfNotPresent"` | image pull policy |
| membership.dex.image.repository | string | `"ghcr.io/formancehq/dex"` | image repository |
| membership.dex.image.tag | string | `"v2.14.0"` | image tag |
| membership.dex.ingress.annotations | object | `{}` | Dex ingress annotations |
| membership.dex.ingress.className | string | `""` | Dex ingress class name |
| membership.dex.ingress.enabled | bool | `true` | Dex ingress enabled |
| membership.dex.ingress.hosts[0] | object | `{"host":"{{ tpl .Values.global.platform.membership.relyingParty.host $ }}","paths":[{"path":"/","pathType":"Prefix"}]}` | Dex ingress host |
| membership.dex.ingress.hosts[0].paths[0] | object | `{"path":"/","pathType":"Prefix"}` | Dex ingress path refer to .Values.global.platform.membership.relyingParty.host.path |
| membership.dex.ingress.hosts[0].paths[0].pathType | string | `"Prefix"` | Dex ingress path type |
| membership.dex.ingress.tls | list | `[]` | Dex ingress tls |
| membership.dex.resources | object | `{}` | Dex resources |

### Portal configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| portal.config.postgresql.auth.database | string | `"portal"` | Database for Portal (overrides `global.postgresql.auth.database`). Portal and Console-v3 must not share a database: both create a `session` table, with different primary keys. The migration job creates this database when it is missing, which needs the `CREATEDB` privilege; without it, create the database beforehand. With images v4.1.1 and earlier, keep the name `portal`: the migration job only creates and checks a database with that exact name. |
| portal.config.postgresqlUrl | string | `""` | PostgreSQL connection URL override (if not set, will be generated from global.postgresql) |

### Other Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.nats.auth.existingSecret | string | `""` |  |
| global.nats.auth.password | string | `""` |  |
| global.nats.auth.secretKeys.password | string | `"password"` |  |
| global.nats.auth.secretKeys.username | string | `"username"` |  |
| global.nats.auth.user | string | `""` |  |
| global.nats.requestTimeout | string | `"60s"` |  |
| global.platform.consoleV3.oauth.client.postLogoutRedirectUris | string | `"- {{ tpl (printf \"%s://%s\" .Values.global.platform.consoleV3.scheme .Values.global.platform.consoleV3.host) $ }}/auth/logout\n"` |  |
| global.platform.consoleV3.oauth.client.redirectUris | string | `"- {{ tpl (printf \"%s://%s\" .Values.global.platform.consoleV3.scheme .Values.global.platform.consoleV3.host) $ }}/auth/login\n- {{ tpl (printf \"%s://%s\" .Values.global.platform.consoleV3.scheme .Values.global.platform.consoleV3.host) $ }}/auth/login-by-org\n"` |  |
| global.platform.ledgerUi.oauth.client.postLogoutRedirectUris | string | `"- {{ tpl (printf \"%s://%s\" .Values.global.platform.ledgerUi.scheme .Values.global.platform.ledgerUi.host) $ }}/auth/logout\n"` |  |
| global.platform.ledgerUi.oauth.client.redirectUris | string | `"- {{ tpl (printf \"%s://%s\" .Values.global.platform.ledgerUi.scheme .Values.global.platform.ledgerUi.host) $ }}/auth/login\n- {{ tpl (printf \"%s://%s\" .Values.global.platform.ledgerUi.scheme .Values.global.platform.ledgerUi.host) $ }}/auth/login-by-org\n"` |  |
| global.platform.membership.oidc.host | string | `"dex.{{ .Values.global.serviceHost }}"` | is the host for the oidc |
| global.platform.membership.oidc.scheme | string | `"https"` | is the scheme for the issuer |
| global.platform.portal.enabled | bool | `true` |  |
| global.platform.portal.oauth.client.existingSecret | string | `""` |  |
| global.platform.portal.oauth.client.postLogoutRedirectUris | string | `"- {{ tpl (printf \"%s://%s\" .Values.global.platform.portal.scheme .Values.global.platform.portal.host) $ }}/auth/logout\n"` |  |
| global.platform.portal.oauth.client.redirectUris | string | `"- {{ tpl (printf \"%s://%s\" .Values.global.platform.portal.scheme .Values.global.platform.portal.host) $ }}/auth/login\n- {{ tpl (printf \"%s://%s\" .Values.global.platform.portal.scheme .Values.global.platform.portal.host) $ }}/auth/login-by-org\n"` |  |
| global.platform.portal.oauth.client.scopes[0] | string | `"accesses"` |  |
| global.platform.portal.oauth.client.scopes[1] | string | `"remember_me"` |  |
| global.platform.portal.oauth.client.scopes[2] | string | `"keep_refresh_token"` |  |
| global.platform.portal.oauth.client.scopes[3] | string | `"on_behalf"` |  |
| global.platform.stargate.serverURL | string | `""` |  |
| global.platform.stargate.tls.disable | bool | `false` |  |
| console.affinity | object | `{}` | Console affinity |
| console.annotations | object | `{}` | Console annotations |
| console.autoscaling.enabled | bool | `false` |  |
| console.autoscaling.maxReplicas | int | `100` |  |
| console.autoscaling.minReplicas | int | `1` |  |
| console.autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| console.aws.targetGroups.http.ipAddressType | string | `"ipv4"` | Target group IP address type |
| console.aws.targetGroups.http.serviceRef.name | string | `"{{ include \"core.fullname\" $ }}"` | Target group service reference name |
| console.aws.targetGroups.http.serviceRef.port | string | `"{{ .Values.service.ports.http.port }}"` | Target group service reference port |
| console.aws.targetGroups.http.targetGroupARN | string | `""` | Target group ARN |
| console.aws.targetGroups.http.targetGroupName | string | `""` | Target group name, used when its ARN is not known before provisioning |
| console.aws.targetGroups.http.targetType | string | `"ip"` | Target group target type |
| console.config.additionalEnv | list | `[]` | Console additional environment variables |
| console.config.cookie.encryptionKey | string | `""` | is used to encrypt a cookie value |
| console.config.cookie.existingSecret | string | `"console-secrets"` | is the name of the secret |
| console.config.cookie.secretKeys | object | `{"encryptionKey":"cookie"}` | is the key contained within the secret |
| console.config.environment | string | `"production"` | Console environment |
| console.config.migration.additionalEnv | list | `[]` | Additional environment variables of the migration job, e.g. NODE_EXTRA_CA_CERTS for the database CA. `config.additionalEnv` is not inherited by the migration job |
| console.config.migration.annotations | object | `{}` | Console job migration annotations Argo CD translate `pre-install,pre-upgrade` to: argocd.argoproj.io/hook: PreSync |
| console.config.migration.serviceAccount.annotations | object | `{}` |  |
| console.config.migration.serviceAccount.create | bool | `true` |  |
| console.config.migration.serviceAccount.name | string | `""` |  |
| console.config.migration.ttlSecondsAfterFinished | string | `""` |  |
| console.config.migration.volumeMounts | list | `[]` |  |
| console.config.migration.volumes | list | `[]` |  |
| console.config.postgresql.auth.database | string | `"console"` |  |
| console.config.sentry.authToken | object | `{"existingSecret":"","secretKeys":{"value":""},"value":""}` | Sentry Auth Token |
| console.config.sentry.dsn | string | `""` | Sentry DSN |
| console.config.sentry.enabled | bool | `false` | Sentry enabled |
| console.config.sentry.environment | string | `""` | Sentry environment |
| console.config.sentry.release | string | `""` | Sentry release |
| console.config.stargate_url | string | `""` | Deprecated |
| console.image.pullPolicy | string | `"IfNotPresent"` | image pull policy |
| console.image.repository | string | `"ghcr.io/formancehq/console"` | image repository |
| console.image.tag | string | `""` | image tag |
| console.imagePullSecrets | list | `[]` | image pull secrets |
| console.ingress.annotations | object | `{}` | ingress annotations |
| console.ingress.className | string | `""` | ingress class name |
| console.ingress.enabled | bool | `true` | ingress enabled |
| console.ingress.hosts[0] | object | `{"host":"{{ tpl .Values.global.platform.console.host $ }}","paths":[{"path":"/","pathType":"Prefix"}]}` | ingress host |
| console.ingress.hosts[0].paths[0] | object | `{"path":"/","pathType":"Prefix"}` | ingress path |
| console.ingress.hosts[0].paths[0].pathType | string | `"Prefix"` | ingress path type |
| console.ingress.labels | object | `{}` | ingress labels |
| console.ingress.tls | list | `[]` | ingress tls |
| console.livenessProbe | object | `{}` | Console liveness probe |
| console.nodeSelector | object | `{}` | Console node selector |
| console.podDisruptionBudget.enabled | bool | `false` | Enable pod disruption budget |
| console.podDisruptionBudget.maxUnavailable | int | `0` | Maximum unavailable pods |
| console.podDisruptionBudget.minAvailable | int | `1` | Minimum available pods |
| console.podSecurityContext | object | `{}` | Pod Security Context |
| console.readinessProbe | object | `{}` | Console readiness probe |
| console.replicas | int | `1` | Number of replicas |
| console.resources | object | `{}` | Console resources |
| console.securityContext | object | `{}` | Container Security Context |
| console.service.annotations | object | `{}` | service annotations |
| console.service.clusterIP | string | `""` | service cluster IP |
| console.service.ports.http | object | `{"port":3000}` | service http port |
| console.service.type | string | `"ClusterIP"` | service type |
| console.serviceAccount.annotations | object | `{}` | Service account annotations |
| console.serviceAccount.create | bool | `true` | Service account creation |
| console.serviceAccount.name | string | `""` | Service account name |
| console.tolerations | list | `[]` | Console tolerations |
| console.volumeMounts | list | `[]` | Console volume mounts |
| console.volumes | list | `[]` | Console volumes |
| console-v3.affinity | object | `{}` | Console affinity |
| console-v3.annotations | object | `{}` | Console annotations  |
| console-v3.autoscaling.enabled | bool | `false` |  |
| console-v3.autoscaling.maxReplicas | int | `100` |  |
| console-v3.autoscaling.minReplicas | int | `1` |  |
| console-v3.autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| console-v3.aws.targetGroups.http.ipAddressType | string | `"ipv4"` | Target group IP address type |
| console-v3.aws.targetGroups.http.serviceRef.name | string | `"{{ include \"core.fullname\" $ }}"` | Target group service reference name |
| console-v3.aws.targetGroups.http.serviceRef.port | string | `"{{ .Values.service.ports.http.port }}"` | Target group service reference port |
| console-v3.aws.targetGroups.http.targetGroupARN | string | `""` | Target group ARN |
| console-v3.aws.targetGroups.http.targetType | string | `"ip"` | Target group target type |
| console-v3.config.additionalEnv | list | `[{"name":"FEATURES_DISABLED","value":"sessions"}]` | Console additional environment variables |
| console-v3.config.cookie.encryptionKey | string | `"changeMe00"` | is used to encrypt a cookie value |
| console-v3.config.cookie.existingSecret | string | `""` | is the name of the secret |
| console-v3.config.cookie.secretKeys | object | `{"encryptionKey":""}` | is the key contained within the secret |
| console-v3.config.environment | string | `"production"` | Console environment |
| console-v3.config.managedStack | string | `"1"` | Enable managed stack mode (1 = enabled, 0 = disabled) |
| console-v3.config.migration.additionalEnv | list | `[]` | Additional environment variables of the migration job, e.g. NODE_EXTRA_CA_CERTS for the database CA. `config.additionalEnv` is not inherited by the migration job |
| console-v3.config.migration.annotations | object | `{}` | Membership job migration annotations Argo CD translate `pre-install,pre-upgrade` to: argocd.argoproj.io/hook: PreSync |
| console-v3.config.migration.serviceAccount.annotations | object | `{}` |  |
| console-v3.config.migration.serviceAccount.create | bool | `true` |  |
| console-v3.config.migration.serviceAccount.name | string | `""` |  |
| console-v3.config.migration.ttlSecondsAfterFinished | string | `""` |  |
| console-v3.config.migration.volumeMounts | list | `[]` |  |
| console-v3.config.migration.volumes | list | `[]` |  |
| console-v3.config.sentry.authToken | object | `{"existingSecret":"","secretKeys":{"value":""},"value":""}` | Sentry Auth Token |
| console-v3.config.sentry.dsn | string | `""` | Sentry DSN |
| console-v3.config.sentry.enabled | bool | `false` | Sentry enabled |
| console-v3.config.sentry.environment | string | `""` | Sentry environment |
| console-v3.config.sentry.release | string | `""` | Sentry release |
| console-v3.config.stargate_url | string | `""` | Deprecated |
| console-v3.image.pullPolicy | string | `"IfNotPresent"` | image pull policy |
| console-v3.image.repository | string | `"ghcr.io/formancehq/console-v3"` | image repository |
| console-v3.image.tag | string | `""` | image tag |
| console-v3.imagePullSecrets | list | `[]` | image pull secrets |
| console-v3.ingress.annotations | object | `{}` | ingress annotations |
| console-v3.ingress.className | string | `""` | ingress class name |
| console-v3.ingress.enabled | bool | `true` | ingress enabled |
| console-v3.ingress.hosts[0] | object | `{"host":"{{ tpl .Values.global.platform.consoleV3.host $ }}","paths":[{"path":"/","pathType":"Prefix"}]}` | ingress host |
| console-v3.ingress.hosts[0].paths[0] | object | `{"path":"/","pathType":"Prefix"}` | ingress path |
| console-v3.ingress.hosts[0].paths[0].pathType | string | `"Prefix"` | ingress path type |
| console-v3.ingress.labels | object | `{}` | ingress labels |
| console-v3.ingress.tls | list | `[]` | ingress tls |
| console-v3.livenessProbe | object | `{}` | Console liveness probe |
| console-v3.nodeSelector | object | `{}` | Console node selector |
| console-v3.podDisruptionBudget.enabled | bool | `false` | Enable pod disruption budget |
| console-v3.podDisruptionBudget.maxUnavailable | int | `0` | Maximum unavailable pods |
| console-v3.podDisruptionBudget.minAvailable | int | `1` | Minimum available pods |
| console-v3.podSecurityContext | object | `{}` | Pod Security Context |
| console-v3.readinessProbe | object | `{}` | Console readiness probe |
| console-v3.replicas | int | `1` | Number of replicas |
| console-v3.resources | object | `{}` | Console resources |
| console-v3.securityContext | object | `{}` | Container Security Context |
| console-v3.service.annotations | object | `{}` | service annotations |
| console-v3.service.clusterIP | string | `""` | service cluster IP |
| console-v3.service.ports.http | object | `{"port":3000}` | service http port |
| console-v3.service.type | string | `"ClusterIP"` | service type |
| console-v3.serviceAccount.annotations | object | `{}` | Service account annotations |
| console-v3.serviceAccount.create | bool | `true` | Service account creation |
| console-v3.serviceAccount.name | string | `""` | Service account name |
| console-v3.tolerations | list | `[]` | Console tolerations |
| console-v3.volumeMounts | list | `[]` | Console volume mounts |
| console-v3.volumes | list | `[]` | Console volumes |
| identity.affinity | object | `{}` | Affinity rules. |
| identity.annotations | object | `{}` | Annotations added to the Deployment. |
| identity.bootstrapVolumeMounts | list | `[]` | Additional bootstrap volume mounts. |
| identity.commonLabels | object | `{}` | Extra labels added to resources and pods, outside immutable selectors. |
| identity.config.additional | object | `{}` | Additional literal ConfigMap entries. |
| identity.config.additionalEnv | list | `[]` | Additional runtime environment variables. |
| identity.config.additionalEnvFrom | list | `[]` | Additional runtime envFrom sources. |
| identity.config.hostname | string | `"0.0.0.0"` | Listen address. |
| identity.config.identitySecret.existingSecret | string | `""` | Existing Secret containing the Better Auth secret. |
| identity.config.identitySecret.secretKeys.secret | string | `""` | Key containing the Better Auth secret. |
| identity.config.identitySecret.value | string | `""` | Better Auth secret. Prefer existingSecret in production. |
| identity.config.mail.from | string | `"noreply@example.com"` | Sender address. |
| identity.config.mail.mailgun.apiKey | string | `""` | Mailgun API key. Prefer existingSecret in production. |
| identity.config.mail.mailgun.domain | string | `""` | Mailgun domain. |
| identity.config.mail.mailgun.existingSecret | string | `""` | Existing Secret containing the Mailgun API key. |
| identity.config.mail.mailgun.region | string | `"us"` | Mailgun region: us or eu. |
| identity.config.mail.mailgun.secretKeys.apiKey | string | `""` | Key containing the Mailgun API key. |
| identity.config.mail.smtp.existingSecret | string | `""` | Existing Secret containing the SMTP password. |
| identity.config.mail.smtp.host | string | `""` | SMTP host. |
| identity.config.mail.smtp.password | string | `""` | SMTP password. Prefer existingSecret in production. |
| identity.config.mail.smtp.port | int | `587` | SMTP port. |
| identity.config.mail.smtp.secretKeys.password | string | `""` | Key containing the SMTP password. |
| identity.config.mail.smtp.secure | bool | `false` | Use implicit SMTP TLS. |
| identity.config.mail.smtp.username | string | `""` | SMTP username. |
| identity.config.mail.transport | string | `"file"` | Mail transport: file, smtp, or mailgun. |
| identity.config.nodeEnv | string | `"production"` | Node environment. |
| identity.config.port | int | `3000` | Listen port. |
| identity.config.publicURL | string | `""` | Public Identity URL. Defaults to global.platform.identity scheme and host. |
| identity.config.relyingPartyID | string | `""` | WebAuthn relying-party ID. Defaults to global.platform.identity.host. |
| identity.database.migration.existingSecret | string | `""` | Existing Secret containing the migration PostgreSQL URI. |
| identity.database.migration.secretKeys.uri | string | `"postgres.uri"` | Key containing the migration PostgreSQL URI. |
| identity.database.migration.uri | string | `""` | Migration PostgreSQL URI. Prefer existingSecret in production. |
| identity.database.runtime.existingSecret | string | `""` | Existing Secret containing the runtime PostgreSQL URI. |
| identity.database.runtime.secretKeys.uri | string | `"postgres.uri"` | Key containing the runtime PostgreSQL URI. |
| identity.database.runtime.uri | string | `""` | Runtime PostgreSQL URI. Prefer existingSecret in production. |
| identity.deployment.progressDeadlineSeconds | int | `300` | Deployment progress deadline. |
| identity.deployment.revisionHistoryLimit | int | `3` | Deployment revision history limit. |
| identity.deployment.strategy.rollingUpdate.maxSurge | int | `1` |  |
| identity.deployment.strategy.rollingUpdate.maxUnavailable | int | `0` |  |
| identity.fullnameOverride | string | `""` | Override the fully qualified application name. |
| identity.hooks.bootstrap.activeDeadlineSeconds | int | `180` | Maximum bootstrap runtime. |
| identity.hooks.bootstrap.annotations | object | `{}` | Hook annotations merged with the Helm defaults. |
| identity.hooks.bootstrap.backoffLimit | int | `0` | Bootstrap retry count. |
| identity.hooks.bootstrap.enabled | bool | `true` | Register or update Membership's confidential OAuth client after migrations. |
| identity.hooks.bootstrap.resources | object | `{"limits":{"cpu":"1","memory":"512Mi"},"requests":{"cpu":"100m","memory":"128Mi"}}` | Bootstrap Job resources. |
| identity.hooks.bootstrap.ttlSecondsAfterFinished | int | `86400` | Successful/failed Job retention. |
| identity.hooks.migration.activeDeadlineSeconds | int | `300` | Maximum migration runtime. |
| identity.hooks.migration.annotations | object | `{}` | Hook annotations merged with the Helm defaults. |
| identity.hooks.migration.backoffLimit | int | `0` | Migration retry count. |
| identity.hooks.migration.enabled | bool | `true` | Run database migrations before installs and upgrades. |
| identity.hooks.migration.resources | object | `{"limits":{"cpu":"1","memory":"512Mi"},"requests":{"cpu":"100m","memory":"128Mi"}}` | Migration Job resources. |
| identity.hooks.migration.ttlSecondsAfterFinished | int | `86400` | Successful/failed Job retention. |
| identity.hooks.serviceAccount.annotations | object | `{}` | Hook ServiceAccount annotations. |
| identity.hooks.serviceAccount.create | bool | `true` | Create a hook ServiceAccount before migration and bootstrap Jobs. |
| identity.hooks.serviceAccount.name | string | `""` | Hook ServiceAccount name. |
| identity.image.digest | string | `""` | Optional image digest, for example sha256:abcdef. |
| identity.image.pullPolicy | string | `"IfNotPresent"` | Identity image pull policy. |
| identity.image.repository | string | `"ghcr.io/formancehq/identity"` | Identity image repository. |
| identity.image.tag | string | `""` | Identity image tag. Defaults to the chart appVersion. |
| identity.imagePullSecrets | list | `[]` | Image pull secrets. |
| identity.ingress.annotations | object | `{}` | Ingress annotations. |
| identity.ingress.className | string | `""` | Ingress class name. |
| identity.ingress.enabled | bool | `false` | Enable the Identity Ingress. |
| identity.ingress.hosts[0].host | string | `"{{ .Values.global.platform.identity.host }}"` |  |
| identity.ingress.hosts[0].paths[0].path | string | `"/"` |  |
| identity.ingress.hosts[0].paths[0].pathType | string | `"Prefix"` |  |
| identity.ingress.labels | object | `{"app.kubernetes.io/component":"runtime"}` | Extra Ingress labels. |
| identity.ingress.tls | list | `[]` | Ingress TLS configuration. |
| identity.initContainers | list | `[]` | Additional init containers. |
| identity.migrationVolumeMounts | list | `[]` | Additional migration volume mounts. |
| identity.nameOverride | string | `""` | Override the chart name. |
| identity.networkPolicy.enabled | bool | `false` | Enable an ingress NetworkPolicy for Identity pods. |
| identity.networkPolicy.ingress | list | `[]` | NetworkPolicy ingress rules. |
| identity.networkPolicy.policyTypes | list | `["Ingress"]` | NetworkPolicy policy types. |
| identity.nodeSelector | object | `{}` | Node selector. |
| identity.podAnnotations | object | `{}` | Annotations added to Identity pods. |
| identity.podLabels | object | `{}` | Extra labels added to Identity pods. |
| identity.podSecurityContext | object | `{"fsGroup":1000,"runAsGroup":1000,"runAsNonRoot":true,"runAsUser":1000,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security context. |
| identity.probes.liveness.enabled | bool | `true` |  |
| identity.probes.liveness.failureThreshold | int | `3` |  |
| identity.probes.liveness.periodSeconds | int | `30` |  |
| identity.probes.liveness.tcpSocket.port | string | `"http"` |  |
| identity.probes.liveness.timeoutSeconds | int | `2` |  |
| identity.probes.readiness.enabled | bool | `true` |  |
| identity.probes.readiness.failureThreshold | int | `3` |  |
| identity.probes.readiness.httpGet.path | string | `"/_info"` |  |
| identity.probes.readiness.httpGet.port | string | `"http"` |  |
| identity.probes.readiness.periodSeconds | int | `10` |  |
| identity.probes.readiness.timeoutSeconds | int | `3` |  |
| identity.probes.startup.enabled | bool | `true` |  |
| identity.probes.startup.failureThreshold | int | `36` |  |
| identity.probes.startup.periodSeconds | int | `5` |  |
| identity.probes.startup.tcpSocket.port | string | `"http"` |  |
| identity.replicaCount | int | `1` | Number of Identity replicas. |
| identity.resources | object | `{"limits":{"cpu":"1","memory":"512Mi"},"requests":{"cpu":"100m","memory":"256Mi"}}` | Identity container resources. |
| identity.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | Container security context. |
| identity.selectorLabels.extra | object | `{"app.kubernetes.io/component":"runtime"}` | Additional immutable selector labels. |
| identity.selectorLabels.includeInstance | bool | `true` | Include app.kubernetes.io/instance in immutable workload selectors. Disable only when adopting a legacy Deployment whose selector omitted it. |
| identity.service.annotations | object | `{}` | Service annotations. |
| identity.service.clusterIP | string | `""` | Service ClusterIP. |
| identity.service.ports.http.nodePort | string | `""` | Optional HTTP NodePort. |
| identity.service.ports.http.port | int | `3000` | Service HTTP port. |
| identity.service.type | string | `"ClusterIP"` | Service type. |
| identity.serviceAccount.annotations | object | `{}` | Runtime ServiceAccount annotations. |
| identity.serviceAccount.automountServiceAccountToken | bool | `false` | Mount the Kubernetes API token in runtime pods. |
| identity.serviceAccount.create | bool | `true` | Create the runtime ServiceAccount. |
| identity.serviceAccount.name | string | `""` | Runtime ServiceAccount name. |
| identity.tolerations | list | `[]` | Tolerations. |
| identity.volumeMounts | list | `[{"mountPath":"/tmp","name":"temporary"},{"mountPath":"/app/apps/identity/.next/cache","name":"next-cache"}]` | Additional runtime volume mounts. |
| identity.volumes | list | `[{"emptyDir":{"sizeLimit":"64Mi"},"name":"temporary"},{"emptyDir":{"sizeLimit":"128Mi"},"name":"next-cache"}]` | Additional volumes mounted by the runtime and hook Jobs. |
| ledger-ui.affinity | object | `{}` | Ledger UI affinity |
| ledger-ui.annotations | object | `{}` | Ledger UI annotations |
| ledger-ui.autoscaling.enabled | bool | `false` |  |
| ledger-ui.autoscaling.maxReplicas | int | `100` |  |
| ledger-ui.autoscaling.minReplicas | int | `1` |  |
| ledger-ui.autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| ledger-ui.aws.targetGroups.http.ipAddressType | string | `"ipv4"` | Target group IP address type |
| ledger-ui.aws.targetGroups.http.serviceRef.name | string | `"{{ include \"core.fullname\" $ }}"` | Target group service reference name |
| ledger-ui.aws.targetGroups.http.serviceRef.port | string | `"{{ .Values.service.ports.http.port }}"` | Target group service reference port |
| ledger-ui.aws.targetGroups.http.targetGroupARN | string | `""` | Target group ARN |
| ledger-ui.aws.targetGroups.http.targetType | string | `"ip"` | Target group target type |
| ledger-ui.config.additionalEnv | list | `[]` | Ledger UI additional environment variables |
| ledger-ui.config.cookie.encryptionKey | string | `""` | is used to encrypt a cookie value |
| ledger-ui.config.cookie.existingSecret | string | `"ledger-ui-secrets"` | is the name of the secret |
| ledger-ui.config.cookie.secretKeys | object | `{"encryptionKey":"cookie"}` | is the key contained within the secret |
| ledger-ui.config.environment | string | `"production"` | Ledger UI environment |
| ledger-ui.config.migration.additionalEnv | list | `[]` | Additional environment variables of the migration job, e.g. NODE_EXTRA_CA_CERTS for the database CA. `config.additionalEnv` is not inherited by the migration job |
| ledger-ui.config.migration.annotations | object | `{}` | Ledger UI job migration annotations Argo CD translate `pre-install,pre-upgrade` to: argocd.argoproj.io/hook: PreSync |
| ledger-ui.config.migration.serviceAccount.annotations | object | `{}` |  |
| ledger-ui.config.migration.serviceAccount.create | bool | `true` |  |
| ledger-ui.config.migration.serviceAccount.name | string | `""` |  |
| ledger-ui.config.migration.ttlSecondsAfterFinished | string | `""` |  |
| ledger-ui.config.migration.volumeMounts | list | `[]` |  |
| ledger-ui.config.migration.volumes | list | `[]` |  |
| ledger-ui.config.sentry.authToken | object | `{"existingSecret":"","secretKeys":{"value":""},"value":""}` | Sentry Auth Token |
| ledger-ui.config.sentry.dsn | string | `""` | Sentry DSN |
| ledger-ui.config.sentry.enabled | bool | `false` | Sentry enabled |
| ledger-ui.config.sentry.environment | string | `""` | Sentry environment |
| ledger-ui.config.sentry.release | string | `""` | Sentry release |
| ledger-ui.config.stargate_url | string | `""` | Deprecated |
| ledger-ui.image.pullPolicy | string | `"IfNotPresent"` | image pull policy |
| ledger-ui.image.repository | string | `"ghcr.io/formancehq/ledger-ui"` | image repository |
| ledger-ui.image.tag | string | `""` | image tag |
| ledger-ui.imagePullSecrets | list | `[]` | image pull secrets |
| ledger-ui.ingress.annotations | object | `{}` | ingress annotations |
| ledger-ui.ingress.className | string | `""` | ingress class name |
| ledger-ui.ingress.enabled | bool | `true` | ingress enabled |
| ledger-ui.ingress.hosts[0] | object | `{"host":"{{ tpl .Values.global.platform.ledgerUi.host $ }}","paths":[{"path":"/","pathType":"Prefix"}]}` | ingress host |
| ledger-ui.ingress.hosts[0].paths[0] | object | `{"path":"/","pathType":"Prefix"}` | ingress path |
| ledger-ui.ingress.hosts[0].paths[0].pathType | string | `"Prefix"` | ingress path type |
| ledger-ui.ingress.labels | object | `{}` | ingress labels |
| ledger-ui.ingress.tls | list | `[]` | ingress tls |
| ledger-ui.livenessProbe | object | `{}` | Ledger UI liveness probe |
| ledger-ui.nodeSelector | object | `{}` | Ledger UI node selector |
| ledger-ui.podDisruptionBudget.enabled | bool | `false` | Enable pod disruption budget |
| ledger-ui.podDisruptionBudget.maxUnavailable | int | `0` | Maximum unavailable pods |
| ledger-ui.podDisruptionBudget.minAvailable | int | `1` | Minimum available pods |
| ledger-ui.podSecurityContext | object | `{}` | Pod Security Context |
| ledger-ui.readinessProbe | object | `{}` | Ledger UI readiness probe |
| ledger-ui.replicas | int | `1` | Number of replicas |
| ledger-ui.resources | object | `{}` | Ledger UI resources |
| ledger-ui.securityContext | object | `{}` | Container Security Context |
| ledger-ui.service.annotations | object | `{}` | service annotations |
| ledger-ui.service.clusterIP | string | `""` | service cluster IP |
| ledger-ui.service.ports.http | object | `{"port":3000}` | service http port |
| ledger-ui.service.type | string | `"ClusterIP"` | service type |
| ledger-ui.serviceAccount.annotations | object | `{}` | Service account annotations |
| ledger-ui.serviceAccount.create | bool | `true` | Service account creation |
| ledger-ui.serviceAccount.name | string | `""` | Service account name |
| ledger-ui.tolerations | list | `[]` | Ledger UI tolerations |
| ledger-ui.volumeMounts | list | `[]` | Ledger UI volume mounts |
| ledger-ui.volumes | list | `[]` | Ledger UI volumes |
| membership.affinity | object | `{}` | Membership affinity |
| membership.annotations | object | `{}` | Membership annotations |
| membership.autoscaling | object | `{}` | Membership autoscaling |
| membership.commonLabels | object | `{}` | DEPRECATED Membership service |
| membership.config.additionalEnv | list | `[]` |  |
| membership.config.admin.networkPolicy.enabled | bool | `true` | Restrict ingress to allowedCallers. Disable only if cluster reachability is intended. |
| membership.config.admin.validation | object | `{}` | Explicit staticClients and organizationSSOTrust metadata for admin validation. Required when the public CONFIG is overridden. |
| membership.config.auth.additionalOAuthClients | list | `[]` | Membership additional oauth clients |
| membership.config.auth.cryptoKey.existingSecret | string | `""` | Existing Kubernetes Secret containing the crypto key. Takes precedence over value; required in production. |
| membership.config.auth.cryptoKey.key | string | `"crypto.key"` | Required key within existingSecret containing the crypto key. |
| membership.config.auth.cryptoKey.value | string | `""` | Required stable key used to encrypt cookies and OIDC state, unless existingSecret is configured. Keep this independent from signingKey. Inline values are intended for local development only. |
| membership.config.auth.loginWithSSO | bool | `false` | Enable login with sso (email selector on login page) |
| membership.config.auth.signingKey.existingSecret | string | `""` | Existing Kubernetes Secret containing the signing key. Takes precedence over value; required when value is empty. |
| membership.config.auth.signingKey.key | string | `"signing.key"` | Required key within existingSecret containing the PEM text. |
| membership.config.auth.signingKey.value | string | `""` | Required PKCS#1 RSA private key as PEM text, unless existingSecret is configured. Prefer existingSecret in production. |
| membership.config.auth.signingPublicKey.existingSecret | string | `""` | Existing Secret holding the PEM-encoded RSA public key for the admin API. |
| membership.config.auth.signingPublicKey.key | string | `"signing.pub"` | Key in existingSecret holding the PEM-encoded RSA public key. |
| membership.config.auth.tokenValidity | object | `{"accessToken":"5m","refreshToken":"72h"}` | According to "nsuµmh" And https://github.com/spf13/cast/blob/e9ba3ce83919192b29c67da5bec158ce024fdcdb/caste.go#L61C3-L61C3 |
| membership.config.fctl | bool | `true` | Enable Fctl |
| membership.config.grpc.existingSecret | string | `""` |  |
| membership.config.grpc.secretKeys.secret | string | `"TOKENS"` |  |
| membership.config.grpc.tokens | list | `[]` | Membership agent grpc token |
| membership.config.job | object | `{"garbageCollector":{"concurrencyPolicy":"Forbid","enabled":false,"resources":{},"restartPolicy":"Never","schedule":"0 0 * * *","startingDeadlineSeconds":200,"suspend":false,"tolerations":[],"volumeMounts":[],"volumes":[]},"invitationGC":{"concurrencyPolicy":"Forbid","resources":{},"restartPolicy":"Never","schedule":"0/30 * * * *","startingDeadlineSeconds":200,"suspend":false,"tolerations":[],"volumeMounts":[],"volumes":[]},"stackLifeCycle":{"concurrencyPolicy":"Forbid","enabled":false,"resources":{},"restartPolicy":"Never","schedule":"*/30 * * * *","startingDeadlineSeconds":200,"suspend":false,"tolerations":[],"volumeMounts":[],"volumes":[]}}` | CronJob to manage the stack life cycle and the garbage collector |
| membership.config.job.garbageCollector | object | `{"concurrencyPolicy":"Forbid","enabled":false,"resources":{},"restartPolicy":"Never","schedule":"0 0 * * *","startingDeadlineSeconds":200,"suspend":false,"tolerations":[],"volumeMounts":[],"volumes":[]}` | Clean expired tokens and refresh tokens after X time |
| membership.config.job.stackLifeCycle | object | `{"concurrencyPolicy":"Forbid","enabled":false,"resources":{},"restartPolicy":"Never","schedule":"*/30 * * * *","startingDeadlineSeconds":200,"suspend":false,"tolerations":[],"volumeMounts":[],"volumes":[]}` | Job create 2 jobs to eaither warn or prune a stacks This does not change the state of the stack WARN: Mark stack Disposable -> trigger a mail PRUNE: Mark stack Warned -> trigger a mail It blocks stack cycles if supendend It is highly recommended to enable it as it is the only way we control |
| membership.config.migration.annotations | object | `{}` | Membership job migration annotations Argo CD translate `pre-install,pre-upgrade` to: argocd.argoproj.io/hook: PreSync |
| membership.config.migration.serviceAccount.annotations | object | `{}` |  |
| membership.config.migration.serviceAccount.create | bool | `true` |  |
| membership.config.migration.serviceAccount.name | string | `""` |  |
| membership.config.migration.ttlSecondsAfterFinished | string | `""` |  |
| membership.config.migration.volumeMounts | list | `[]` |  |
| membership.config.migration.volumes | list | `[]` |  |
| membership.config.oidc | object | `{"clientId":"membership","clientSecret":"changeMe","connectors":[],"existingSecret":"","scopes":["openid","email","federated:id"],"secretKeys":{"secret":""}}` | Membership relying party connection url (used with Dex only) |
| membership.config.oidc.clientId | string | `"membership"` | Membership oidc client id |
| membership.config.oidc.clientSecret | string | `"changeMe"` | Membership oidc client secret |
| membership.config.oidc.connectors | list | `[]` | Add external connectors |
| membership.config.oidc.existingSecret | string | `""` | Membership oidc existing secret |
| membership.config.oidc.scopes | list | `["openid","email","federated:id"]` | Membership oidc redirect uri |
| membership.config.oidc.scopes[2] | string | `"federated:id"` | Membership Dex federated id scope |
| membership.config.oidc.secretKeys | object | `{"secret":""}` | Membership oidc secret key |
| membership.config.publisher.clientID | string | `"membership"` |  |
| membership.config.publisher.jetstream.replicas | int | `1` |  |
| membership.config.publisher.topicMapping | string | `"membership"` |  |
| membership.config.stack.additionalModules[0] | string | `"Payments"` |  |
| membership.config.stack.additionalModules[1] | string | `"Stargate"` |  |
| membership.config.stack.cycle.delay.disable | string | `"72h"` |  |
| membership.config.stack.cycle.delay.disablePollingDelay | string | `"1m"` |  |
| membership.config.stack.cycle.delay.disposable | string | `"360h"` |  |
| membership.config.stack.cycle.delay.prune | string | `"720h"` |  |
| membership.config.stack.cycle.delay.prunePollingDelay | string | `"1m"` |  |
| membership.config.stack.cycle.delay.warn | string | `"72h"` |  |
| membership.config.stack.cycle.dryRun | bool | `true` |  |
| membership.config.stack.minimalStackModules[0] | string | `"Auth"` |  |
| membership.config.stack.minimalStackModules[1] | string | `"Ledger"` |  |
| membership.config.stack.minimalStackModules[2] | string | `"Gateway"` |  |
| membership.config.wizard.job.annotations | object | `{}` |  |
| membership.config.wizard.job.labels | object | `{}` |  |
| membership.config.wizard.job.ttlSecondsAfterFinished | int | `300` | Seconds after which the wizard Job is eligible for cleanup (e.g. 300) |
| membership.config.wizard.setup | string | `"users: []\norganizations: []\nregions: []\nstacks: []"` | Wizard bootstrap config (users, organizations, regions, stacks). Rendered under "wizard:" in /config/config.yaml. |
| membership.debug | bool | `false` | Membership debug |
| membership.dev | bool | `false` | Membership dev, disable ssl verification |
| membership.fullnameOverride | string | `""` | Membership fullname override |
| membership.image.pullPolicy | string | `"IfNotPresent"` | Membership image pull policy |
| membership.image.repository | string | `"ghcr.io/formancehq/membership"` | Membership image repository |
| membership.image.tag | string | `""` | Membership image tag |
| membership.imagePullSecrets | list | `[]` | Membership image pull secrets |
| membership.ingress.annotations | object | `{}` | Membership ingress annotations |
| membership.ingress.className | string | `""` | Membership ingress class name |
| membership.ingress.enabled | bool | `true` | Membership ingress enabled |
| membership.ingress.hosts[0] | object | `{"host":"{{ tpl .Values.global.platform.membership.host $ }}","paths":[{"path":"/api","pathType":"Prefix"}]}` | Membership ingress host |
| membership.ingress.hosts[0].paths[0] | object | `{"path":"/api","pathType":"Prefix"}` | Membership ingress path |
| membership.ingress.hosts[0].paths[0].pathType | string | `"Prefix"` | Membership ingress path type |
| membership.ingress.labels | object | `{}` | Membership ingress labels |
| membership.ingress.tls | list | `[]` | Membership ingress tls |
| membership.initContainers | list | `[]` | Membership init containers |
| membership.nameOverride | string | `""` | Membership name override |
| membership.nodeSelector | object | `{}` | Membership node selector |
| membership.podDisruptionBudget.enabled | bool | `false` | Enable pod disruption budget |
| membership.podDisruptionBudget.maxUnavailable | int | `0` | Maximum unavailable pods |
| membership.podDisruptionBudget.minAvailable | int | `1` | Minimum available pods |
| membership.podSecurityContext | object | `{}` | Membership pod security context |
| membership.replicaCount | int | `1` | Count of replicas |
| membership.resources | object | `{}` | Membership resources |
| membership.securityContext.capabilities | object | `{"drop":["ALL"]}` | Membership security context capabilities drop |
| membership.securityContext.readOnlyRootFilesystem | bool | `true` | Membership security context read only root filesystem |
| membership.securityContext.runAsNonRoot | bool | `true` | Membership security context run as non root |
| membership.securityContext.runAsUser | int | `1000` | Membership security context run as user |
| membership.service.annotations | object | `{}` | service annotations |
| membership.service.clusterIP | string | `""` | service cluster IP |
| membership.service.ports.grpc.port | int | `8082` | service grpc port |
| membership.service.ports.http | object | `{"port":8080}` | service http port |
| membership.service.type | string | `"ClusterIP"` | service type |
| membership.serviceAccount.annotations | object | `{}` | Service account annotations |
| membership.serviceAccount.create | bool | `true` | Service account creation |
| membership.serviceAccount.name | string | `""` | Service account name |
| membership.tolerations | list | `[]` | Membership tolerations |
| membership.topologySpreadConstraints | list | `[]` | Membership topology spread constraints (Deployment only). A constraint without labelSelector selects the membership pods. |
| membership.volumeMounts | list | `[]` | Membership volume mounts |
| membership.volumes | list | `[]` | Membership volumes |
| portal.affinity | object | `{}` | Portal affinity |
| portal.annotations | object | `{}` | Portal annotations  |
| portal.autoscaling.enabled | bool | `false` |  |
| portal.autoscaling.maxReplicas | int | `100` |  |
| portal.autoscaling.minReplicas | int | `1` |  |
| portal.autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| portal.config.additionalEnv | list | `[]` | Additional environment variables |
| portal.config.cookie.existingSecret | string | `""` | Cookie existing secret |
| portal.config.cookie.secret | string | `"changeMe2"` | Cookie secret |
| portal.config.cookie.secretKeys | object | `{"secret":""}` | Cookie secret key |
| portal.config.environment | string | `"production"` | Portal environment |
| portal.config.featuresDisabled[0] | string | `"notifications"` |  |
| portal.config.featuresDisabled[1] | string | `"sessions"` |  |
| portal.config.managedStack | string | `"1"` | Enable managed stack mode (1 = enabled, 0 = disabled) |
| portal.config.migration.additionalEnv | list | `[]` | Additional environment variables of the migration job, e.g. NODE_EXTRA_CA_CERTS for the database CA. `config.additionalEnv` is not inherited by the migration job |
| portal.config.migration.annotations | object | `{}` | Membership job migration annotations Argo CD translate `pre-install,pre-upgrade` to: argocd.argoproj.io/hook: PreSync |
| portal.config.migration.serviceAccount.annotations | object | `{}` |  |
| portal.config.migration.serviceAccount.create | bool | `true` |  |
| portal.config.migration.serviceAccount.name | string | `""` |  |
| portal.config.migration.ttlSecondsAfterFinished | string | `""` |  |
| portal.config.migration.volumeMounts | list | `[]` |  |
| portal.config.migration.volumes | list | `[]` |  |
| portal.config.sentry.authToken | object | `{"existingSecret":"","secretKeys":{"value":""},"value":""}` | Sentry Auth Token |
| portal.config.sentry.dsn | string | `""` | Sentry DSN |
| portal.config.sentry.enabled | bool | `false` | Sentry enabled |
| portal.config.sentry.environment | string | `""` | Sentry environment |
| portal.config.sentry.release | string | `""` | Sentry release |
| portal.image.pullPolicy | string | `"IfNotPresent"` | image pull policy |
| portal.image.repository | string | `"ghcr.io/formancehq/portal"` | image repository |
| portal.image.tag | string | `""` | image tag |
| portal.imagePullSecrets | list | `[]` |  |
| portal.ingress.annotations | object | `{}` | ingress annotations |
| portal.ingress.className | string | `""` | ingress class name |
| portal.ingress.enabled | bool | `true` | ingress enabled |
| portal.ingress.hosts[0] | object | `{"host":"{{ tpl .Values.global.platform.portal.host $ }}","paths":[{"path":"/","pathType":"Prefix"}]}` | ingress host |
| portal.ingress.hosts[0].paths[0] | object | `{"path":"/","pathType":"Prefix"}` | ingress path |
| portal.ingress.hosts[0].paths[0].pathType | string | `"Prefix"` | ingress path type |
| portal.ingress.labels | object | `{}` | ingress labels |
| portal.ingress.tls | list | `[]` | ingress tls |
| portal.livenessProbe | object | `{}` | Portal liveness probe |
| portal.nodeSelector | object | `{}` | Portal node selector |
| portal.podDisruptionBudget.enabled | bool | `false` | Enable pod disruption budget |
| portal.podDisruptionBudget.maxUnavailable | int | `0` | Maximum unavailable pods |
| portal.podDisruptionBudget.minAvailable | int | `1` | Minimum available pods |
| portal.podSecurityContext | object | `{}` | Pod Security Context |
| portal.readinessProbe | object | `{}` | Portal readiness probe |
| portal.replicas | int | `1` | Number of replicas |
| portal.resources | object | `{}` | Portal resources |
| portal.securityContext | object | `{}` | Container Security Context |
| portal.service.annotations | object | `{}` | service annotations |
| portal.service.clusterIP | string | `""` | service cluster IP |
| portal.service.ports.http | object | `{"port":3000}` | service http port |
| portal.service.type | string | `"ClusterIP"` | service type |
| portal.serviceAccount.annotations | object | `{}` | Service account annotations |
| portal.serviceAccount.create | bool | `true` | Service account creation |
| portal.serviceAccount.name | string | `""` | Service account name |
| portal.tolerations | list | `[]` | Portal tolerations |
| portal.topologySpreadConstraints | list | `[]` | Portal topology spread constraints (Deployment only). A constraint without labelSelector selects the portal pods. |
| portal.volumeMounts | list | `[]` |  |
| portal.volumes | list | `[]` | Portal volumes |
