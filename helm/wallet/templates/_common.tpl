{{/*
#################################################################################
#  Copyright (c) 2026 Zentralverband der Deutschen Elektro- und Informationstechnischen Handwerke (ZVEH)
#
#  See the NOTICE file(s) distributed with this work for additional
#  information regarding copyright ownership.
#
#  This program and the accompanying materials are made available under the
#  terms of the Apache License, Version 2.0 which is available at
#  https://www.apache.org/licenses/LICENSE-2.0.
#
#  Unless required by applicable law or agreed to in writing, software
#  distributed under the License is distributed on an "AS IS" BASIS, WITHOUT
#  WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the
#  License for the specific language governing permissions and limitations
#  under the License.
#
#  SPDX-License-Identifier: Apache-2.0
#################################################################################
*/}}

{{/*
Shared helpers for constructx-connector, wallet and issuer-wallet.
This file must be identical in all three charts except for the helper prefix.
Resolution order in every helper: global.<key> -> local value -> derived default.
Chart specific helpers belong into _helpers.tpl.
Values shared by all charts live directly below global (e.g. global.imagePullSecrets).
Values that differ per chart live below global.<globalKey> (e.g. global.wallet.fullname),
where <globalKey> is defined per chart in _helpers.tpl.
*/}}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
global.<globalKey>.fullname -> fullnameOverride -> derived from release and chart name
*/}}
{{- define "wallet.fullname" -}}
{{- $global := .Values.global | default dict -}}
{{- $override := dig (include "wallet.globalKey" .) "fullname" (.Values.fullnameOverride | default "") $global -}}
{{- if $override }}
{{- $override | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Defines the Vault URL. Rendered with tpl to allow references like {{ .Release.Name }}.
global.vault.url -> vault.hashicorp.url
*/}}
{{- define "wallet.vault.url" -}}
{{- $global := .Values.global | default dict -}}
{{- tpl (dig "vault" "url" (.Values.vault.hashicorp.url | default "") $global | required "vault.hashicorp.url or global.vault.url is required") . -}}
{{- end -}}

{{/*
Defines the Vault token used at runtime. Empty if the token is provided by autoInit.
global.vault.token -> vault.hashicorp.token
*/}}
{{- define "wallet.vault.token" -}}
{{- $global := .Values.global | default dict -}}
{{- dig "vault" "token" (.Values.vault.hashicorp.token | default "") $global -}}
{{- end -}}

{{/*
Defines the vault initialization mode.
global.vault.mode -> vaultInit.mode
*/}}
{{- define "wallet.vault.mode" -}}
{{- $global := .Values.global | default dict -}}
{{- dig "vault" "mode" (.Values.vaultInit.mode | default "") $global -}}
{{- end -}}

{{/*
Defines if Hashicorp Vault is used (hashicorp-dev | hashicorp-persistent). Returns "true" or "false".
*/}}
{{- define "wallet.usesHashicorpVault" -}}
{{- has (include "wallet.vault.mode" .) (list "hashicorp-dev" "hashicorp-persistent") -}}
{{- end -}}

{{/*
Defines if autoInit is enabled. Returns "true" or "false".
Usage: {{- if eq (include "wallet.vault.autoInit.enabled" .) "true" }}
global.vault.autoInit.enabled -> vaultInit.autoInit.enabled
*/}}
{{- define "wallet.vault.autoInit.enabled" -}}
{{- $global := .Values.global | default dict -}}
{{- dig "vault" "autoInit" "enabled" (.Values.vaultInit.autoInit.enabled | default false) $global -}}
{{- end -}}

{{/*
Defines the name of the Secret holding unseal key and root token.
Defaults to <fullname>-vault-keys (derived from the release name), so each instance gets a unique
Secret without configuration. Charts that SHARE one Vault must pin a common name explicitly via
global.vault.autoInit.keysSecretName (or vaultInit.autoInit.keysSecretName), which still wins.
global.vault.autoInit.keysSecretName -> vaultInit.autoInit.keysSecretName -> <fullname>-vault-keys
*/}}
{{- define "wallet.vault.autoInit.keysSecretName" -}}
{{- $global := .Values.global | default dict -}}
{{- $default := printf "%s-vault-keys" (include "wallet.fullname" .) -}}
{{- dig "vault" "autoInit" "keysSecretName" (.Values.vaultInit.autoInit.keysSecretName | default $default) $global -}}
{{- end -}}

{{/*
Defines the file path for the audit device. Empty skips enabling the audit device.
global.vault.autoInit.auditPath -> vaultInit.autoInit.auditPath
*/}}
{{- define "wallet.vault.autoInit.auditPath" -}}
{{- $global := .Values.global | default dict -}}
{{- dig "vault" "autoInit" "auditPath" (.Values.vaultInit.autoInit.auditPath | default "") $global -}}
{{- end -}}

{{/*
Defines the secret path without trailing slash, e.g. "/v1/secret". Single source for the KV mount.
global.vault.secretPath -> vault.hashicorp.paths.secret
*/}}
{{- define "wallet.vault.secretPath" -}}
{{- $global := .Values.global | default dict -}}
{{- dig "vault" "secretPath" (.Values.vault.hashicorp.paths.secret | default "") $global | trimSuffix "/" -}}
{{- end -}}

{{/*
Defines the KV-v2 mount, derived from the secret path ("/v1/secret" -> "secret").
*/}}
{{- define "wallet.vault.kvMount" -}}
{{- include "wallet.vault.secretPath" . | trimPrefix "/v1/" -}}
{{- end -}}

{{/*
Defines if the vault-init job for hashicorp vault does run
*/}}
{{- define "wallet.vaultInit.jobEnabled" -}}
{{- and .Values.vaultInit.enabled (eq (include "wallet.usesHashicorpVault" .) "true") -}}
{{- end -}}

{{/*
Defines the image of the vault-init job and the wait-for-app-token init container.
global.vaultInit.image.{repository,tag} -> vaultInit.image.{repository,tag}
*/}}
{{- define "wallet.vaultInit.image" -}}
{{- $global := .Values.global | default dict -}}
{{- $repository := dig "vaultInit" "image" "repository" (.Values.vaultInit.image.repository | default "alpine") $global -}}
{{- $tag := dig "vaultInit" "image" "tag" (.Values.vaultInit.image.tag | default "3.24") $global -}}
{{- printf "%s:%v" $repository $tag -}}
{{- end -}}

{{/*
Defines Vault Token Secret Name for autoInit
*/}}
{{- define "wallet.appTokenSecretName" -}}
{{- printf "%s-vault-deployment-token" (include "wallet.fullname" .) -}}
{{- end -}}

{{/*
Defines if the vault unsealer is rendered. Returns "true" or "false".
Requires a Vault installed by this chart (install.vault), mode=hashicorp-persistent and autoInit.
*/}}
{{- define "wallet.vault.unsealer.enabled" -}}
{{- $enabled := dig "autoInit" "unsealer" "enabled" false .Values.vaultInit -}}
{{- and .Values.install.vault (eq (include "wallet.vault.mode" .) "hashicorp-persistent") (eq (include "wallet.vault.autoInit.enabled" .) "true") $enabled | toString -}}
{{- end -}}

{{/*
Defines the PostgreSQL host.
global.postgresql.host -> postgresql.host -> <release>-postgresql
*/}}
{{- define "wallet.postgresql.host" -}}
{{- $global := .Values.global | default dict -}}
{{- $local := .Values.postgresql.host | default (printf "%s-postgresql" .Release.Name) -}}
{{- tpl (dig "postgresql" "host" $local $global) . -}}
{{- end -}}

{{/*
Defines the PostgreSQL port.
global.postgresql.port -> postgresql.port -> 5432
*/}}
{{- define "wallet.postgresql.port" -}}
{{- $global := .Values.global | default dict -}}
{{- dig "postgresql" "port" (.Values.postgresql.port | default 5432) $global -}}
{{- end -}}

{{/*
Defines the JDBC URL.
- global.postgresql.host set: built from host, port and postgresql.auth.database
- postgresql.jdbcUrl set: rendered with tpl (backwards compatible)
- otherwise: built from host, port and postgresql.auth.database
postgresql.jdbcParams (optional) is appended as query string.
*/}}
{{- define "wallet.postgresql.jdbcUrl" -}}
{{- $global := .Values.global | default dict -}}
{{- if and .Values.postgresql.jdbcUrl (not (dig "postgresql" "host" "" $global)) -}}
{{- tpl .Values.postgresql.jdbcUrl . -}}
{{- else -}}
{{- printf "jdbc:postgresql://%s:%v/%s" (include "wallet.postgresql.host" .) (include "wallet.postgresql.port" .) (.Values.postgresql.auth.database | required "postgresql.auth.database is required") -}}
{{- with .Values.postgresql.jdbcParams }}?{{ . }}{{ end -}}
{{- end -}}
{{- end -}}

{{/*
Name of the Secret holding the database credentials (EDC_DATASOURCE_DEFAULT_USER/_PASSWORD).
Consumed by the deployment and, in an umbrella, by the shared PostgreSQL (customUser.existingSecret).
*/}}
{{- define "wallet.datasourceSecretName" -}}
{{- printf "%s-datasource-credentials" (include "wallet.fullname" .) -}}
{{- end -}}

{{/*
Renders EDC_DATASOURCE_DEFAULT_PASSWORD from postgresql.auth.existingSecret if present.
Usage inside env: {{- include "wallet.datasource.passwordEnv" . | nindent 12 }}
*/}}
{{- define "wallet.datasource.passwordEnv" -}}
{{- with .Values.postgresql.auth.existingSecret }}
- name: EDC_DATASOURCE_DEFAULT_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ tpl . $ | quote }}
      key: {{ dig "secretKeys" "adminPasswordKey" "postgres-password" $.Values.postgresql.auth | quote }}
{{- end }}
{{- end -}}

{{/*
Defines imagePullSecrets: global + local (+ optional extra list), as {name: ...}, without duplicates.
Renders the complete "imagePullSecrets:" block or nothing.
Usage: {{- include "wallet.imagePullSecrets" (dict "context" $) | nindent 6 }}
       {{- include "wallet.imagePullSecrets" (dict "context" $ "extra" .Values.wallet.imagePullSecrets) | nindent 6 }}
*/}}
{{- define "wallet.imagePullSecrets" -}}
{{- $global := .context.Values.global | default dict -}}
{{- $all := concat (dig "imagePullSecrets" list $global) (.context.Values.imagePullSecrets | default list) (.extra | default list) -}}
{{- $secrets := list -}}
{{- range $all -}}
{{- if kindIs "string" . -}}
{{- $secrets = append $secrets (dict "name" .) -}}
{{- else -}}
{{- $secrets = append $secrets (dict "name" (get . "name")) -}}
{{- end -}}
{{- end -}}
{{- with ($secrets | uniq) }}
imagePullSecrets:
{{- toYaml . | nindent 2 }}
{{- end -}}
{{- end -}}

{{/*
Defines custom ca certificates: local merged with global. Local wins on equal keys.
Usage: {{- $certs := include "wallet.customCaCerts" . | fromYaml }}
*/}}
{{- define "wallet.customCaCerts" -}}
{{- $global := .Values.global | default dict -}}
{{- merge (deepCopy (.Values.customCaCerts | default dict)) (dig "customCaCerts" dict $global) | toYaml -}}
{{- end -}}

{{/*
Defines the ingress class of an ingress entry.
global.ingress.className -> ingresses[].className
Usage inside range: {{ include "wallet.ingress.className" (dict "context" $ "item" .) }}
*/}}
{{- define "wallet.ingress.className" -}}
{{- $global := .context.Values.global | default dict -}}
{{- dig "ingress" "className" (.item.className | default "") $global -}}
{{- end -}}

{{/*
Defines the cert-manager cluster issuer of an ingress entry.
global.ingress.clusterIssuer -> ingresses[].certManager.clusterIssuer
*/}}
{{- define "wallet.ingress.clusterIssuer" -}}
{{- $global := .context.Values.global | default dict -}}
{{- dig "ingress" "clusterIssuer" ((.item.certManager).clusterIssuer | default "") $global -}}
{{- end -}}

{{/*
Defines the annotations of an ingress entry as YAML, including cert-manager annotations.
external-dns follows the resolved host if the annotation is missing or only repeats ingresses[].hostname.
Usage: {{- $annotations := include "wallet.ingress.annotations" (dict "context" $ "item" . "host" $host) | fromYaml }}
*/}}
{{- define "wallet.ingress.annotations" -}}
{{- $annotations := deepCopy (.item.annotations | default dict) -}}
{{- $dnsKey := "external-dns.alpha.kubernetes.io/hostname" -}}
{{- if or (not (hasKey $annotations $dnsKey)) (eq (get $annotations $dnsKey | toString) (.item.hostname | default "" | toString)) -}}
{{- $_ := set $annotations $dnsKey .host -}}
{{- end -}}
{{- with (include "wallet.ingress.clusterIssuer" .) -}}
{{- $_ := set $annotations "cert-manager.io/cluster-issuer" . -}}
{{- end -}}
{{- with (.item.certManager).issuer -}}
{{- $_ := set $annotations "cert-manager.io/issuer" . -}}
{{- end -}}
{{- toYaml $annotations -}}
{{- end -}}

{{/*
Defines the name of the ServiceAccount of the vault-init job.
*/}}
{{- define "wallet.vaultInit.serviceAccountName" -}}
{{- printf "%s-vault-init" (include "wallet.fullname" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Defines the name of the Vault policy of the scoped app token.
Unique per chart, so charts sharing one Vault do not overwrite each other's policy.
*/}}
{{- define "wallet.vault.appPolicyName" -}}
{{- printf "%s-deployment" (include "wallet.fullname" .) -}}
{{- end -}}