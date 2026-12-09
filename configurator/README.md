# Construct-X EDC Python Library

Authors:
Finn Elbl (felbl@uni-wuppertal.de) - TMDT - University of Wuppertal
Alexander Paulus (paulus@uni-wuppertal.de) - TMDT - University of Wuppertal

`cx_edc_client` is a small Python client for operating one Construct-X
EDC connector and executing common data-exchange workflows. It provides an
application-facing API for connector lifecycle operations, participant
onboarding, asset publication, catalog access, contract negotiation, transfers,
and authorized HTTP requests through Endpoint Data References (EDRs).

It packages a local Docker-based deployment of the essential components of an EDC.
The client can also operate an existing, fully configured connector without
accessing its wallet, Vault, or Docker host.

## Features

- Operate a Docker-based connector deployment;
- Operate an existing connector through its Management API;
- Publish HTTP assets, policies, and contract definitions;
- Unpublish assets without deleting their source data;
- Retrieve catalogs and select offers;
- Negotiate contracts;
- Execute pull and `HttpData-PUSH` transfers;

Trusted issuer administration is intentionally excluded. Holder registration,
attestations, and credential definitions remain the responsibility of the
issuer operator.

## Requirements

- Python 3.11 or newer
- Docker with the Compose plugin for local lifecycle operations
- Access to a compatible trusted issuer for local participant onboarding
- Public TCP ports 80 and 443 for standalone HTTPS and ACME certificate issuance
- A valid public domain for a local deployment
- Compatible Control Plane and Data Plane images for the bundled deployment

## Setup

### Installation
Run these commands from `configurator/` to install the library and its CLI:
```sh
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -e .
```

Use `pip install -e ".[dev]"` when developing or running the tests.

### Runtime Images

`edc start` pulls missing runtime images from GitHub Container Registry (GHCR),
using the references in `docker/.docker.env`. The defaults use the Construct-X
Control Plane, Data Plane, and Wallet `0.18.2-1`, all with PostgreSQL Vault.
EDC 0.18.2 includes the credential verification fix for
[CVE-2026-126086](https://gitlab.eclipse.org/security/cve-assignment/-/work_items/566).
For an existing deployment, follow [Upgrading from 0.17](#upgrading-from-017)
before running `edc start` with these images.

Authenticate with GHCR if needed:

```sh
docker login ghcr.io
```

Operating an existing connector through its Management API does not require
local images.

### Configuration
Create the runtime environment file from the shipped example
```sh
cp .env.example .env
```

Adjust the contained values _before_ starting the connector.

The example targets the Construct-X Prod issuer and its
`Con-X-Membership-v0.1` credential definition.

Important settings include:

| Variable                                | Format                                                              | Comment                                                                          |
|-----------------------------------------|---------------------------------------------------------------------|----------------------------------------------------------------------------------|
| `CONNECTOR_DOMAIN`                      | connector.example.org                                               | Public domain of the participants EDC server                                     |
| `ACME_EMAIL`                            | admin@example.org                                                   | Email to retrieve a LetsEncrypt Certificate                                      |
| `PARTICIPANT_DID`                       | did:web:<connector-domain>:<participant-id>                         | DID of the operator participant                                                  |
| `PARTICIPANT_CONTEXT_ID`                | <participant-id>                                                    | Participant context in the wallet                                                |
| `TRUSTED_ISSUER_DID`                    | `did:web:issuer.prod.construct-x.net`                               | DID of the Construct-X Prod membership issuer.                                  |
| `ISSUER_CONTEXT`                        | con-x-issuer                                                        | Prodided by the dataspace operator                                               |
| `TRUSTED_ISSUER_CREDENTIAL_SERVICE_URL` | https://<issuer-host>/api/credentials/v1/participants/<issuer-id>   | Provided by the dataspace operator.                                              |
| `TRUSTED_ISSUER_ISSUANCE_SERVICE_URL`   | https://<issuer-host>/api/issuance/v1beta/participants/<issuer-id> | Provided by the dataspace operator.                                              |

The public paths can be overwritten by uncommenting the respective lines in .env.
If not set explicitly, those values are generated using `CONNECTOR_DOMAIN` as a base URL.

| Variable                             | Format                                                                        | Comment                                                           |
|--------------------------------------|-------------------------------------------------------------------------------|-------------------------------------------------------------------|
| `PARTICIPANT_DSP_CALLBACK_ADDRESS`   | https://<connector-domain>/dsp                                                | Public participant DSP base URL, auto-generated if not set        |
| `PARTICIPANT_DATAPLANE_PUBLIC_URL`   | https://<connector-domain>/public                                             | Public participant dataplane URL, auto-generated if not set       |
| `PARTICIPANT_CREDENTIAL_SERVICE_URL` | https://<connector-domain>/api/credentials/v1/participants/<participant-id>   | Public participant credential endpoint, auto-generated if not set |
| `PARTICIPANT_ISSUER_SERVICE_URL`     | https://<connector-domain>/api/issuance/v1beta/participants/<participant-id> | Public participant issuance endpoint, auto-generated if not set   |
| `CONNECTOR_MANAGEMENT_API`           | https://<connector-domain>/management                                         | Control Plane Management API, auto-generated if not set            |

For peer catalog and contract requests, use the versioned DSP endpoint
`https://<peer-domain>/dsp/2025-1`. The configured `/dsp` callback base shown by
`edc status` is not the complete peer endpoint.

The following settings should be changed to random secrets

| Variable                       | Format           | Comment                         |
|--------------------------------|------------------|---------------------------------|
| `POSTGRES_PASSWORD`            | <random>         | Database password               |
| `WALLET_SUPERUSER_KEY`         | YWRtaW4.<random> | Local wallet administration key |
| `CONNECTOR_MANAGEMENT_API_KEY` | <random>         | Control Plane API Key           |

Relative paths are resolved against the current working directory. Connector
settings are validated when the configuration is loaded. Database, wallet, and
trusted issuer settings are validated only when local onboarding is started.

Run `edc config` to create or update the common connector settings
interactively. Local deployment secrets still need to be set directly in
`.env`.

### Operate an Existing Connector

An existing connector must already be deployed, onboarded, and equipped with a
valid participant identity and membership credential. The library only needs
access to its Management API and public DSP endpoint; it does not need direct
access to the connector wallet or Vault.

Configure these values in `.env`:

```text
CONNECTOR_DOMAIN=connector.example.org
CONNECTOR_MANAGEMENT_API=https://connector.example.org/management
CONNECTOR_MANAGEMENT_API_KEY=<management-api-key>
PARTICIPANT_DID=did:web:connector.example.org:user
PARTICIPANT_CONTEXT_ID=user
PARTICIPANT_DSP_CALLBACK_ADDRESS=https://connector.example.org/dsp
```

`CONNECTOR_MANAGEMENT_API` and `PARTICIPANT_DSP_CALLBACK_ADDRESS` are generated
from `CONNECTOR_DOMAIN` when they are not set explicitly.

Verify the connection:

```bash
edc status
```

Afterwards, use `edc publish`, `edc request`, and `edc send-file` as described
below. Do not run `edc start`; that command starts the bundled local deployment
and requires the local deployment settings.

## Connector Lifecycle

The SQL Vault imports startup keys from Docker Compose secrets and stores them
in PostgreSQL. The Wallet uses its own database, and both planes share the
Connector Vault. The startup key files are kept beside the participant state.
Keep these files and database backups private.

For a previous HashiMock deployment, use a new stack with fresh volumes and
participant state, or plan a separate migration of the existing secrets.

### Upgrading from 0.17

The upstream [0.18.2 update](https://github.com/project-construct-x/constructx-edc/pull/22)
requires fresh PostgreSQL databases for deployments based on 0.17 or older.
Changing only the image tags is not a supported database migration. Updating
the library does not automatically migrate or reset a running deployment.

A full reset removes assets, policies, contract definitions, negotiated
agreements, transfer state, EDRs, SQL Vault secrets, and wallet participants,
keys, and credentials. Files in `share/`, downloaded files, and separate
backend services are not deleted by the reset.

Before proceeding, stop new negotiations and transfers. Record the published
assets, including their data addresses, policies, and contract definitions so
they can be recreated. Keep a private backup of the PostgreSQL data, `.env`,
`docker/.docker.env`, participant state, and startup key files if any of the
old state must remain recoverable. An old database backup is for recovery
with the old images, not for importing into 0.18.2.

#### Reset a disposable local stack

Use this only for the bundled Compose deployment when all of its database
state may be discarded. Run from `configurator/` in the same Python
environment as before:

1. Stop the old stack without removing its data: `edc stop`.
2. Update the checkout and installed library:

   ```sh
   git pull --ff-only origin main
   python -m pip install -e .
   ```

   If Git reports local changes or diverging branches, stop and resolve them
   without discarding the deployment configuration. Keep the existing
   `.env`, domain, DID, participant context, and deployment secrets.
   If `docker/.docker.env` has local changes, preserve its port settings
   and update all three image references to `0.18.2-1` as shown below.
3. Pull the replacement images before removing any data:

   ```sh
   docker pull ghcr.io/project-construct-x/wallet-sql-vault:0.18.2-1
   docker pull ghcr.io/project-construct-x/con-x-controlplane-postgresql-vault:0.18.2-1
   docker pull ghcr.io/project-construct-x/con-x-dataplane-postgresql-vault:0.18.2-1
   ```

4. Run `edc stop --remove` and confirm the deletion. This deletes **all**
   databases and local bootstrap state in this stack, including the wallet.
5. Run `edc start`. It recreates the local participant and requests a new
   membership credential. It does not register holders or change
   attestations at the issuer. The existing issuer registration can remain
   if the DID and membership permissions are unchanged.
6. Republish the assets and restore their intended policies and contract
   definitions. Check `edc status`, then test a catalog request and a new
   end-to-end transfer with another participant.

Old EDRs and agreements are not restored by republishing assets; consumers
must negotiate new contracts. Keep source files and backend service URLs
unchanged where possible. If a data address uses a Vault secret alias, restore
the corresponding secret as well.

For a deployment whose identity or history must be retained, do not use
`edc stop --remove`. Plan a separate migration with isolated new databases
and an explicit wallet and secret migration. Kubernetes deployments must be
upgraded through their Helm/ArgoCD configuration; local CLI lifecycle
commands do not upgrade a remote connector.

#### Startup

The startup phase consists of these operations:

1. Prepare the SQL Vault startup keys and start Traefik, PostgreSQL, and the participant wallet;
2. Create or reuse the participant context;
3. Prepare the participant client secret for the Connector Vault;
4. Reuse an existing membership credential or request one from the trusted
   issuer;
5. Wait for the credential;
6. Start the Control Plane and Data Plane.

Participant bootstrap state is stored in `.state/participant.json` unless configured otherwise.
This file contains sensitive credentials and must not be committed or shared.

After installing the Python package, the EDC CLI is available via the `edc` command.
**Run this from the base directory, not within `src`!**

**Note:** Before starting the connector, register your wallet as a holder at
the central issuer. Email your domain-based `did:web` (`PARTICIPANT_DID` in
`.env`) to [david.goerzig@arena2036.de](mailto:david.goerzig@arena2036.de) and
[saud.khan@arena2036.de](mailto:saud.khan@arena2036.de).

Start the connector using:

```bash
edc start
```
This will run all six phases of the startup phase.

#### Data Exchange

Once the connector is running, assets can be published or requested at any time.

Publish the included sample file:

```bash
edc publish --label "Materialdaten" --source share/materialdaten.json --content-type json
```

where:

- `--label` specifies the human-readable asset name.
- `--source` specifies either an HTTP endpoint or a file located in the `share/` directory.
- `--content-type` optionally specifies the asset's MIME type. Short forms such as `json`, `txt`, and `png` are also supported.

The repository includes `share/materialdaten.json` and the `uploads/` and
`downloads/` directories. They are available immediately after cloning.
Personal files added to these directories are ignored by Git.

`edc start` also creates any missing directories, including a custom downloads
directory, before starting Docker. Existing directories and their contents are
preserved. The directories are created by the user running the command.

Place the file in `share/` first and include `share/` in the source path when
running the command from the project directory.

Unpublish an asset:

```bash
edc unpublish --assetid <asset-id>
```

Omit `--assetid` to select an asset from your own catalog. Both modes ask for
confirmation; `-y` skips it.

Unpublishing removes contract definitions that select this asset by its exact
ID, as created by `publish`. The asset, its policies, source data, and existing
contracts remain. Shared contract definitions using other selectors are not
changed; they must be adjusted separately if they also offer the asset.

Request assets from another connector:

```bash
edc request --did <participant-did> --endpoint <dsp-endpoint>
```

If no asset is specified, the available catalog entries are displayed and an asset can be selected interactively.

To directly request a specific asset:

```bash
edc request --did <participant-did> --endpoint <dsp-endpoint> --assetid <asset-id>
```

### Call an HTTP Service with a Text File

`edc send-file` sends the content of a local UTF-8 text file as an authorized
HTTP `POST` request through an Endpoint Data Reference. It performs catalog
discovery, contract negotiation, and EDR retrieval before calling the selected
provider service. The HTTP response is stored in `downloads/`; its file
extension is derived from the response `Content-Type`.

Supported inputs include JSON, CSV, XML, and other UTF-8 text files.
Binary input formats such as DOCX, PDF, ZIP, and images are not supported by
this request path.

The following tested counterpart is available on the external demo connector:

```text
Participant DID: did:web:dataspace-portal.com:dataspace-portal
DSP endpoint:    https://dataspace-portal.com/dsp/2025-1
```

The service implementation is available separately in the
[semantic-mapper repository](https://git.uni-wuppertal.de/tmdt/projects/construct-x/semantic-mapper)
and can also be deployed with its included Docker Compose configuration.

Send a delivery-note JSON file to its semantic mapping service:

```bash
edc send-file \
  --did did:web:dataspace-portal.com:dataspace-portal \
  --endpoint https://dataspace-portal.com/dsp/2025-1 \
  --assetid delivery-note-semantic-mapper \
  --file uploads/delivery-note.json
```

The mapped JSON response is saved as `downloads/delivery-note.json`. Omit
`--file` to select a file from `uploads/` interactively. Omit `--assetid` to
select a compatible service from the provider catalog.

#### Shutdown

Stop the connector stack:

```bash
edc stop
```

> **Warning:** `edc stop --remove` deletes the local connector state, the startup key files, and all databases, including the SQL Vault. The connector must be onboarded again before it can participate in data exchange.

## Python Library Usage

All operations are also available separately as part of the ConnectorClient in `src/client.py`.

Refer to the example flows in the `flows` directory for a usage reference.
**Run the flow scripts from the base directory, not within `flows`!**

>Flow scripts can also be executed directly. Modify the default values in each script to the desired endpoints and assets.

### Publish an HTTP Asset

See `flows/publish_asset.py` for an example.

```python
from client import ConnectorClient

client = ConnectorClient()
published = client.publish_http_asset(
    label="Demo asset",
    source_url="https://backend.example.org/data/demo.json",
    asset_id="demo-asset",
)
```

The source URL must be reachable from the provider Data Plane. A fixed asset ID
produces stable policy and contract definition IDs. Existing objects are reused
on HTTP `409`; changed data addresses are not updated automatically.

### Unpublish an Asset

```python
client.unpublish_asset("demo-asset")
```

This uses the configured Management API and does not require wallet or Vault
access. The returned dictionary contains the asset ID and the removed contract
definition IDs. Republishing the same asset ID recreates its offer.

### Request an Asset

See `flows/request_catalog_and_asset.py` for an example.
For all data transfers, _peer_ refers to the remote EDC while _participant_ refers to the active EDC operator.

```python
from client import ConnectorClient

client = ConnectorClient()
catalog = client.fetch_catalog(peer_did="<peer-did>", peer_dsp="<peer-dsp>")
offer = catalog.select_offer(index=0)
result = client.request_http_asset(
   peer_did="<peer-did>",
   peer_dsp="<peer-dsp>",
   offer=offer,
)
```

## Running the local EDC behind an external proxy

By default, this setup runs as a standalone HTTPS service and binds ports 80
and 443. Set `USE_EDGE_PROXY=true` only when a separate edge proxy and the
external Docker network `tmdt-edge-ingress` already exist.

With `USE_EDGE_PROXY=true`, `docker/compose.edge.yml` removes the connector
Traefik's host port bindings and attaches it to `tmdt-edge-ingress` under the
alias `constructx-edc`. The upstream edge proxy must terminate public TLS and
forward HTTP to `http://constructx-edc:443`, preserving the original Host
header. Port 443 is an internal HTTP listener in this mode.

The respective EDC API documentation is available in the [constructx-edc repository](https://github.com/project-construct-x/constructx-edc).
