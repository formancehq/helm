# Formance regions Helm chart

![Version: 3.32.0](https://img.shields.io/badge/Version-3.32.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)
Formance Private Regions Helm Chart

## Requirements

| Repository | Name | Version |
|------------|------|---------|
| file://../agent | agent | 2.X |
| file://../core | core | 1.X |
| oci://ghcr.io/formancehq/helm | connectivity-operator | 1.0.0-beta.6 |
| oci://ghcr.io/formancehq/helm | ledger-operator | 3.0.0-rc.6 |
| oci://ghcr.io/formancehq/helm | operator | 3.X |

## Maintainers

| Name | Email | Url |
| ---- | ------ | --- |
| Formance Team | <support@formance.com> |  |

## Source Code

* <https://github.com/formancehq/helm/tree/main/charts/regions>

## Migration

#### Ledger image v3.0.0-rc.6 (regions 3.31.0)

The default Ledger image and the `v4.0-beta` Stack profile now select RC.6. Deploy regions 3.30.0 first to install the RC.6 Operator. Plan a full stop for each RC.5 cluster before advancing its image. To defer the transition, keep `ledger-operator.ledgerImage.tag` and `versions.files.v4.0-beta.ledger` pinned to `v3.0.0-rc.5` and retain any per-cluster RC.5 image pins. Follow the [RC.6 upgrade notes](https://github.com/formancehq/ledger/releases/tag/v3.0.0-rc.6#upgrade-notes) before changing those pins.

#### Ledger Operator v3.0.0-rc.6 (regions 3.30.0)

Install the RC.6 Operator before upgrading Ledger clusters. In regions 3.30.0, the default Ledger image and the `v4.0-beta` Stack profile still use RC.5. Schedule downtime for each cluster before advancing it to RC.6. Drain all RC.5 voters, keep their WAL and data volumes, and stop all RC.5 servers before starting any RC.6 server. Finish active restores before the upgrade because RC.6 removes `RestoreService.ValidateRestore`. Keep a verified RC.5 recovery point. See the [Ledger upgrade notes](https://github.com/formancehq/ledger/releases/tag/v3.0.0-rc.6#upgrade-notes).

#### Ledger image v3.0.0-rc.5 (regions 3.29.0)

Starting with regions 3.29.0, the implicit Ledger image and the `v4.0-beta` Stack profile default to RC.5. Upgrading to this chart restarts every Ledger cluster that does not pin its own image tag on RC.5. Complete the RC.4 to RC.5 operator and CRD migration below first, and pin `ledger-operator.ledgerImage.tag` to `v3.0.0-rc.4` on clusters that you are not ready to stop yet.

#### Ledger v3.0.0-rc.4 to rc.5 (regions 3.28.x)

Regions 3.28.x upgraded the Ledger Operator to RC.5 while keeping the implicit Ledger image and Stack profile at RC.4 so clusters could be upgraded one at a time. The stop and migration requirements below still apply to every RC.4 cluster that moves to RC.5. RC.4 to RC.5 requires a complete, operator-managed stop. Drain every RC.4 Ledger node and retain its WAL and data volumes before starting RC.5; do not run RC.4 and RC.5 voters together. The service gRPC revision remains 40, but clients reading aggregate volumes must upgrade with the servers because `AggregatedVolume.input` and `.output` now use `BigUint`. RC.5 cannot restore incremental backup artifacts from earlier RCs. Before upgrading the operator, stop it, finish backup Jobs, delete the old `BackupRun` and `Backup` resources, install the new CRDs, recreate `Backup` resources with the single `spec.schedule` string, and then start the new operator. Create and verify a new RC.5 checkpoint. Binary rollback to RC.4 closes when storage schema migration commits. Follow the [Ledger upgrade procedure](https://github.com/formancehq/ledger/blob/v3.0.0-rc.5/docs/ops/upgrades.md#rc4--rc5-peer-service-migration) and [Backup CRD migration](https://github.com/formancehq/ledger/blob/v3.0.0-rc.5/docs/ops/backup-restore.md#crd-migration-for-checkpoint-only-scheduling) before deploying this chart to an existing RC.4 cluster.

#### Ledger v3.0.0-rc.3 to rc.4

Drain the cluster and stop every RC.3 Ledger node before starting any RC.4 node. Retain the WAL and data volumes; do not run RC.3 and RC.4 voters together. The first native RC.4 proposal payload appended to the WAL closes the RC.3 rollback window. Follow the [Ledger upgrade procedure](https://github.com/formancehq/ledger/blob/v3.0.0-rc.4/docs/ops/upgrades.md#proposal-payload-cutover) before deploying this chart to an existing RC.3 cluster.

#### EE Licence

Membership now need a EE licence. You can get a licence from the Formance team. The licence is valid for 1 cluster.
Then configure it through the `global.licence.token` and `global.licence.clusterID` values. See [Licence configuration](#licence-configuration) for more information.

**Homepage:** <https://formance.com>

## Values

### Global configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.debug | bool | `false` | Enable global debug |
| global.monitoring.logs.enabled | bool | `true` | Enable logging |
| global.monitoring.logs.format | string | `"json"` | Format |
| global.monitoring.logs.level | string | `"info"` | Level: Info, Debug, Error |
| global.monitoring.traces.batch | bool | `false` | Enable otel batching |
| global.monitoring.traces.enabled | bool | `false` | Enable otel tracing |
| global.monitoring.traces.endpoint | string | `""` | Endpoint |
| global.monitoring.traces.exporter | string | `"otlp"` | Exporter |
| global.monitoring.traces.insecure | bool | `true` | Insecure |
| global.monitoring.traces.mode | string | `"grpc"` | Mode |
| global.monitoring.traces.port | int | `4317` | Port |

### Licence configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.licence.clusterID | string | `""` | Obtain your licence cluster id with `kubectl get ns kube-system -o jsonpath='{.metadata.uid}'` |
| global.licence.createSecret | bool | `true` | Licence Secret with label `formance.com/stack: any` |
| global.licence.existingSecret | string | `""` | Licence Client Token as a secret |
| global.licence.issuer | string | `"https://license.formance.cloud/keys"` | Licence Environment |
| global.licence.secretKeys.token | string | `"token"` | Hardcoded in the operator |
| global.licence.token | string | `""` | Licence Client Token delivered by contacting [Formance](https://formance.com) |

### Monitoring configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.monitoring.support.authSecret | string | `""` | Secret name containing the bearer token for auth. Defaults to the licence secret if empty. |
| global.monitoring.support.authSecretKey | string | `""` | Key within the auth secret that contains the token |
| global.monitoring.support.enabled | bool | `false` | Enable Formance support telemetry forwarding (opt-in). Requires operator chart >= 3.12.0. |
| global.monitoring.support.endpoint | string | `"https://otel-support.internal.frmnc.net"` | Formance support collector endpoint |
| global.monitoring.support.resourceAttributes | object | `{}` | Resource attributes added to all signals sent to this endpoint |
| global.monitoring.support.stackSelector | object | `{"matchExpressions":[{"key":"formance.com/stack","operator":"Exists"}]}` | Stack selector for the support OtelExporterEndpoint |

### Connectivity Operator configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| operator.connectivity.enabled | bool | `false` | Enable the Connectivity Operator (requires operator.enabled and operator.ledger.enabled) |

### Ledger Operator configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| operator.enabled | bool | `true` | Enable the Formance Operator |
| operator.ledger.enabled | bool | `false` | Enable the Ledger v3 Operator (requires operator.enabled) |

### Other Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.serviceHost | string | `""` |  |
| global.serviceName | string | `"agent"` | TORework |
| agent.agent.authentication.clientID | string | `"REGION_ID"` |  |
| agent.agent.authentication.clientSecret | string | `""` |  |
| agent.agent.authentication.issuer | string | `"https://app.formance.cloud/api"` |  |
| agent.agent.authentication.mode | string | `"bearer"` |  |
| agent.agent.baseUrl | string | `"https://sandbox.formance.cloud"` |  |
| agent.agent.id | string | `"aws-eu-west-1-sandbox"` |  |
| agent.enabled | bool | `false` |  |
| agent.image.tag | string | `""` |  |
| agent.server.address | string | `"app.formance.cloud:443"` |  |
| agent.server.tls.enabled | bool | `true` |  |
| agent.server.tls.insecureSkipVerify | bool | `true` |  |
| fullnameOverride | string | `""` |  |
| ledger-operator.image.tag | string | `"v3.0.0-rc.6"` |  |
| ledger-operator.ledgerImage.tag | string | `"v3.0.0-rc.6"` |  |
| nameOverride | string | `""` |  |
| operator.fullnameOverride | string | `"operator"` |  |
| operator.image.repository | string | `"ghcr.io/formancehq/operator"` |  |
| operator.image.tag | string | `""` |  |
| operator.nameOverride | string | `"operator"` |  |
| operator.operator-crds.create | bool | `false` |  |
| operator.operator.disableWebhooks | bool | `false` |  |
| operator.operator.enableLeaderElection | bool | `true` |  |
| operator.operator.env | string | `"private"` |  |
| operator.operator.metricsAddr | string | `":8080"` |  |
| operator.operator.probeAddr | string | `":8081"` |  |
| operator.operator.region | string | `"private"` |  |
| settings | object | `{}` |  |
| stacks | object | `{}` |  |
| versions.allowDefaultVersion | bool | `false` |  |
| versions.create | bool | `true` |  |
| versions.files."v2.0".auth | string | `"v2.6.3"` |  |
| versions.files."v2.0".gateway | string | `"v2.3.1"` |  |
| versions.files."v2.0".ledger | string | `"v2.0.33"` |  |
| versions.files."v2.0".orchestration | string | `"v2.0.33"` |  |
| versions.files."v2.0".payments | string | `"v2.0.33"` |  |
| versions.files."v2.0".reconciliation | string | `"v2.0.33"` |  |
| versions.files."v2.0".search | string | `"v2.0.33"` |  |
| versions.files."v2.0".stargate | string | `"v2.2.2"` |  |
| versions.files."v2.0".wallets | string | `"v2.0.33"` |  |
| versions.files."v2.0".webhooks | string | `"v2.0.33"` |  |
| versions.files."v2.1".auth | string | `"v2.6.3"` |  |
| versions.files."v2.1".gateway | string | `"v2.3.1"` |  |
| versions.files."v2.1".ledger | string | `"v2.1.7"` |  |
| versions.files."v2.1".orchestration | string | `"v2.0.33"` |  |
| versions.files."v2.1".payments | string | `"v2.0.33"` |  |
| versions.files."v2.1".reconciliation | string | `"v2.0.33"` |  |
| versions.files."v2.1".search | string | `"v2.0.33"` |  |
| versions.files."v2.1".stargate | string | `"v2.2.2"` |  |
| versions.files."v2.1".wallets | string | `"v2.1.5"` |  |
| versions.files."v2.1".webhooks | string | `"v2.4.1"` |  |
| versions.files."v2.2".auth | string | `"v2.6.3"` |  |
| versions.files."v2.2".gateway | string | `"v2.3.1"` |  |
| versions.files."v2.2".ledger | string | `"v2.2.59"` |  |
| versions.files."v2.2".orchestration | string | `"v2.0.33"` |  |
| versions.files."v2.2".payments | string | `"v2.0.33"` |  |
| versions.files."v2.2".reconciliation | string | `"v2.0.33"` |  |
| versions.files."v2.2".stargate | string | `"v2.2.2"` |  |
| versions.files."v2.2".wallets | string | `"v2.1.5"` |  |
| versions.files."v2.2".webhooks | string | `"v2.4.1"` |  |
| versions.files."v3.0".auth | string | `"v2.6.3"` |  |
| versions.files."v3.0".gateway | string | `"v2.3.1"` |  |
| versions.files."v3.0".ledger | string | `"v2.2.59"` |  |
| versions.files."v3.0".orchestration | string | `"v2.1.1"` |  |
| versions.files."v3.0".payments | string | `"v3.0.19"` |  |
| versions.files."v3.0".reconciliation | string | `"v2.3.1"` |  |
| versions.files."v3.0".stargate | string | `"v2.2.2"` |  |
| versions.files."v3.0".wallets | string | `"v2.1.5"` |  |
| versions.files."v3.0".webhooks | string | `"v2.4.1"` |  |
| versions.files."v3.1".auth | string | `"v2.6.3"` |  |
| versions.files."v3.1".gateway | string | `"v2.3.1"` |  |
| versions.files."v3.1".ledger | string | `"v2.3.24"` |  |
| versions.files."v3.1".orchestration | string | `"v2.4.1"` |  |
| versions.files."v3.1".payments | string | `"v3.0.19"` |  |
| versions.files."v3.1".reconciliation | string | `"v2.3.1"` |  |
| versions.files."v3.1".stargate | string | `"v2.2.2"` |  |
| versions.files."v3.1".wallets | string | `"v2.1.5"` |  |
| versions.files."v3.1".webhooks | string | `"v2.4.1"` |  |
| versions.files."v3.2".auth | string | `"v2.6.3"` |  |
| versions.files."v3.2".gateway | string | `"v2.5.0"` |  |
| versions.files."v3.2".ledger | string | `"v2.4.18"` |  |
| versions.files."v3.2".mcp | string | `"v0.3.0"` |  |
| versions.files."v3.2".orchestration | string | `"v2.7.1"` |  |
| versions.files."v3.2".payments | string | `"v3.4.9"` |  |
| versions.files."v3.2".reconciliation | string | `"v2.5.1"` |  |
| versions.files."v3.2".stargate | string | `"v2.2.4"` |  |
| versions.files."v3.2".wallets | string | `"v2.2.2"` |  |
| versions.files."v3.2".webhooks | string | `"v2.5.5"` |  |
| versions.files."v4.0-beta".auth | string | `"v2.6.3"` |  |
| versions.files."v4.0-beta".connectivity | string | `"v1.0.0-beta.6"` |  |
| versions.files."v4.0-beta".gateway | string | `"v2.5.0"` |  |
| versions.files."v4.0-beta".ledger | string | `"v3.0.0-rc.6"` |  |
| versions.files."v4.0-beta".stargate | string | `"v2.2.4"` |  |
| versions.files.default.auth | string | `"v0.4.4"` |  |
| versions.files.default.gateway | string | `"v2.0.18"` |  |
| versions.files.default.ledger | string | `"v1.10.14"` |  |
| versions.files.default.orchestration | string | `"v0.2.1"` |  |
| versions.files.default.payments | string | `"v1.0.0-rc.5"` |  |
| versions.files.default.reconciliation | string | `"v0.1.0"` |  |
| versions.files.default.search | string | `"v0.10.0"` |  |
| versions.files.default.stargate | string | `"v0.1.10"` |  |
| versions.files.default.wallets | string | `"v0.4.6"` |  |
| versions.files.default.webhooks | string | `"v2.0.18"` |  |
| agent.affinity | object | `{}` |  |
| agent.agent.additionalBaseUrls | list | `[]` |  |
| agent.agent.authentication.clientID | string | `""` | Mode: Bearer |
| agent.agent.authentication.clientSecret | string | `""` | Mode: Beare |
| agent.agent.authentication.existingSecret | string | `""` | Existing Secret |
| agent.agent.authentication.issuer | string | `"https://app.formance.cloud/api"` |  |
| agent.agent.authentication.mode | string | `"bearer"` | mode: token|bearer |
| agent.agent.authentication.secretKeys.secret | string | `""` |  |
| agent.agent.authentication.token | string | `""` | Mode: Token |
| agent.agent.baseUrl | string | `""` |  |
| agent.agent.id | string | `"b7549a16-f74a-4815-ab1e-bb8ef1c3833b"` |  |
| agent.agent.outdated | bool | `false` | Any region: - this flag is sync by the server - it will mark the associated region as outdated and will block any new Creation/Enable/Restore |
| agent.agent.production | bool | `false` | Only for public region This flag is not sync by the server |
| agent.config.monitoring.serviceName | string | `"agent"` |  |
| agent.debug | bool | `false` |  |
| agent.fullnameOverride | string | `""` |  |
| agent.image.pullPolicy | string | `"IfNotPresent"` |  |
| agent.image.repository | string | `"ghcr.io/formancehq/agent"` |  |
| agent.image.tag | string | `""` |  |
| agent.imagePullSecrets | list | `[]` |  |
| agent.nameOverride | string | `""` |  |
| agent.nodeSelector | object | `{}` |  |
| agent.podAnnotations | object | `{}` |  |
| agent.podSecurityContext | object | `{}` |  |
| agent.resources.limits.cpu | string | `"100m"` |  |
| agent.resources.limits.memory | string | `"128Mi"` |  |
| agent.resources.requests.cpu | string | `"100m"` |  |
| agent.resources.requests.memory | string | `"128Mi"` |  |
| agent.securityContext | object | `{}` |  |
| agent.server.address | string | `"app.formance.cloud:443"` |  |
| agent.server.tls.enabled | bool | `true` |  |
| agent.server.tls.insecureSkipVerify | bool | `true` |  |
| agent.serviceAccount.annotations | object | `{}` |  |
| agent.tolerations | list | `[]` |  |
