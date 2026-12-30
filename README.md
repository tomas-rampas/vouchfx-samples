# vouchfx-samples

[![Samples CI](https://github.com/tomas-rampas/vouchfx-samples/actions/workflows/samples-ci.yml/badge.svg?branch=main)](https://github.com/tomas-rampas/vouchfx-samples/actions/workflows/samples-ci.yml?query=branch%3Amain)
[![Docs](https://img.shields.io/badge/docs-GitHub_Pages-blue)](https://samples.vouchfx.io/)
[![License](https://img.shields.io/github/license/tomas-rampas/vouchfx-samples)](https://github.com/tomas-rampas/vouchfx-samples/blob/main/LICENSE)

Real-world working samples for [vouchfx](https://github.com/tomas-rampas/vouchfx) — the engine that compiles declarative `.e2e.yaml` integration tests into C#, orchestrates your full container topology with .NET Aspire, and proves a distributed system works end-to-end. Clone this repository, run one command, and watch vouchfx test a real polyglot system: REST API calls fanning out into database writes, broker events, cache entries, and outbound webhooks — all in one coherent business-transaction narrative, all proven end-to-end.

## .NET compatibility

The .NET samples, runners and migration sources target `net10.0`, and .NET 10 is the
only supported SDK and runtime; `global.json` pins it. The engine source at
[`ENGINE_PIN`](ENGINE_PIN) targets `net10.0`, as every engine release from 1.4.0 does, so
bootstrap builds it as it is and no runtime roll-forward is involved.
Published `vouchfx` tools from 1.4.0 onwards install with the plain `dotnet tool install` command. The
[compatibility workflow](https://github.com/tomas-rampas/vouchfx-samples/blob/main/.github/workflows/dotnet-compatibility.yml)
builds the .NET samples and migration sources and launches the custom provider
runner on an isolated installation that holds only .NET 10. Samples CI also runs every
source sample, installed sample and migration against .NET 10, including the .NET 10
application container images. Engine releases up to 1.2.1 target an earlier runtime;
installing one of those on a host with only .NET 10 needs the explicit opt-in described in
the running guide.

The [version compatibility table](https://vouchfx.io/compatibility/) lists the runtime target
for each Core release it covers and whether and how these samples validated it.

## The Sample Catalogue

Application samples drive a business transaction through a real service and its database, broker or cache. Infrastructure-only samples exercise a dependency directly. Browse the providers and technology pairing for each:

| Sample | Language / Stack | Transaction Under Test | vouchfx Providers Exercised |
|--------|------------------|------------------------|-----------------------------|
| **[orders-dotnet](samples/orders-dotnet/)** | ASP.NET Core 10 + C# | Customer places order → Postgres row → Kafka event → outbound webhook callback | `http.rest`, `db-assert.postgres`, `mq-expect.kafka`, `webhook-listen.http` |
| **[orders-dotnet-compose](samples/orders-dotnet-compose/)** | Shared ASP.NET Core 10 app + user-supplied Compose | The same five assertions with Compose-owned PostgreSQL, Kafka and callback routing; supported by the pinned source engine | `http.rest`, `db-assert.postgres`, `mq-expect.kafka`, `webhook-listen.http` |
| **[inventory-python](samples/inventory-python/)** | FastAPI + Python 3.12 | Create item → MySQL row + Redis cache entry → RabbitMQ event | `http.rest`, `db-assert.mysql`, `cache-assert.redis`, `mq-expect.rabbitmq` |
| **[payments-java](samples/payments-java/)** | Spring Boot 3.3 + Java 17 | Authorise payment → SQL Server row → NATS JetStream event → SMTP receipt email | `http.rest`, `db-assert.sqlserver`, `mq-expect.nats`, `mail-expect.smtp` |
| **[ledger-jsonrpc](samples/ledger-jsonrpc/)** | Node.js 22 + JSON-RPC 2.0 | Ledger transactions (REST) → Postgres row → Kafka event → independent worker role consuming an injected adjustment | `rpc.json-rpc` (Community), `db-assert.postgres`, `mq-publish.kafka`, `mq-expect.kafka`, `script.csharp` — **custom runner** |
| **[kafka-mtls](samples/kafka-mtls/)** | Kafka + PEM certificates | Produce and consume over a mutually authenticated broker listener | `mq-publish.kafka`, `mq-expect.kafka` |

Each sample's `README.md` walks through the transaction, the code, the suite design, and what success looks like.

**Migrating from an existing test estate?** [`migrations/`](migrations/) holds three worked porting examples — a Postman collection, a hand-rolled xUnit integration test, and a SpecFlow feature — each pairing the genuine before-artefact with a runnable `.e2e.yaml` port and a field-by-field mapping table. The guide is published at [Migrating to vouchfx](https://samples.vouchfx.io/docs/migrating.html); run all three ported suites with `scripts/run-migrations.sh` (or `.ps1`).

## Quick Start

**Prerequisites:** .NET 10 SDK, Docker with Linux containers, Git. See [`docs/RUNNING.md`](docs/RUNNING.md) for the full list and background.

This checkout builds the engine from the source commit in [`ENGINE_PIN`](ENGINE_PIN).
The dated records under [`docs/validation/`](docs/validation/core-1.2.0-source-validation-2026-10-22.md)
are historical evidence for the engine versions they name, not results for the current pin:
the [Core 1.2.0 source validation record](docs/validation/core-1.2.0-source-validation-2026-10-22.md)
covers the 1.2.0 source commit, and the [Core 1.2.0 installed acceptance record](docs/validation/core-1.2.0-installed-acceptance-2026-10-22.md)
covers the official 1.2.0 CLI. The [Core 1.0.7](docs/validation/core-1.0.7-source-validation-2026-10-17.md) and
[Core 1.0.6](docs/validation/core-1.0.6-acceptance.md) records preserve earlier source and
official installed-package evidence. Samples CI exercises the current pin. `ledger-jsonrpc`
retains its custom source runner; source and installed-package runs are separate evidence.

Two commands from the repository root:

```bash
# 1. Fetch and build the pinned vouchfx engine (one-time)
./scripts/bootstrap.sh

# 2. Build a sample's Docker image and run its suite
./scripts/run-sample.sh orders-dotnet
```

On Windows (PowerShell):

```powershell
.\scripts\bootstrap.ps1
.\scripts\run-sample.ps1 orders-dotnet
```

Bootstrap can print NuGet audit warnings (`NU1901` to `NU1904`) for packages in the pinned engine,
and the build continues. See
[package audit warnings](docs/RUNNING.md#package-audit-warnings-from-the-pinned-engine) for what they mean.

After bootstrapping, run all six samples sequentially in source mode. Supply a fresh
disposable credential for the Compose variant:

```bash
unset VOUCHFX_SAMPLES_CLI VOUCHFX_SAMPLES_CLI_VERSION
read -rsp 'Isolated database password: ' VOUCHFX_COMPOSE_PASSWORD; printf '\n'
export VOUCHFX_COMPOSE_PASSWORD
./scripts/run-sample.sh all
```

`all` enumerates all six sample directories, including `orders-dotnet-compose`, which the pinned source engine supports. Installed CLI mode refuses `ledger-jsonrpc` because it needs its custom source runner, so installed `all` reports a nonzero result. Run that custom-provider sample separately in source mode; see [candidate selection and custom-runner limits](docs/RUNNING.md#validate-an-installed-cli-candidate).

The [Kafka mutual-TLS sample](samples/kafka-mtls/README.md) documents its certificate setup and
broker prerequisites. The runner invokes its setup script before running the suite.

To validate an **installed CLI candidate**, set `VOUCHFX_SAMPLES_CLI` to its executable path or
command name and `VOUCHFX_SAMPLES_CLI_VERSION` to the exact version declared by that candidate.
Both runners check `--version` before setup or Docker, and bypass source bootstrap entirely.
See [installed candidate validation](docs/RUNNING.md#validate-an-installed-cli-candidate) for commands
and the custom-provider limitation. This mode does not use `ENGINE_PIN`.

Reports land in `out/`:

- `out/<sample>-results.xml` — JUnit XML (for IDE test-result integrations and CI)
- `out/<sample>-report.html` — self-contained HTML report; open directly in a browser

## How the Samples Configure the System Under Test

Each suite declares the services it tests and the infrastructure it needs in its `environment:` block. Here's an excerpt from the orders-dotnet sample:

```yaml
environment:
  services:
    orders-api:
      image: vouchfx-samples-orders-dotnet:local
      httpPort: 8080
      env:
        ConnectionStrings__orders: "${conn:ordersdb}"
        KAFKA_BOOTSTRAP: "${conn:broker}"

  dependencies:
    ordersdb:
      type: postgres
    broker:
      type: kafka
```

The engine resolves `${conn:<dependency>}` and `${conn:<dependency>.<field>}` tokens (e.g. `.host`, `.port`, `.database`, `.username`, `.password`) to container-reachable addresses at topology build time. Most samples use the inline environment model and, by default, the engine commit pinned in [`ENGINE_PIN`](ENGINE_PIN). [orders-dotnet-compose](samples/orders-dotnet-compose/) instead selects a user-supplied Docker Compose environment through `environment.source`, while retaining the same five business assertions and shared application. The pinned source engine supports its TCP bindings and native healthcheck readiness. Installed candidate execution uses the selected executable; consult [`docs/RUNNING.md`](docs/RUNNING.md) for compatibility and prerequisites. SaaS and Kubernetes are not execution formats supplied by this checkout. A matching core source checkout also supplies the separate three-step `examples/compose-orders` HTTP/PostgreSQL control.

## What "Proven" Means

The vouchfx engine separates **four** distinct verdicts — this is deliberate and is the single most important thing to understand when reading a test result. The full taxonomy, with exit-code mappings and what each verdict means for your product, is documented in the engine's [blueprint](https://vouchfx.io/01_Technical_Architecture_and_Engineering_Blueprint/) § 12.1. In brief:

- **Pass** — every assertion held; the system works as built.
- **Fail** — an assertion failed; a genuine defect exists in the code.
- **Environment Error** — infrastructure broke before the system under test was meaningfully exercised (a container failed to start, an image pull failed, a health check never turned green). This is not a code defect.
- **Inconclusive** — the engine could not determine correctness in time (a timeout, a network partition, an upstream event that never arrived). Not a verdict on the code itself.

`Fail` always returns exit `1`. The standard sample runner also gates `EnvironmentError` (exit `3`) with `--fail-on-env-error` and `Inconclusive` (exit `4`) with `--fail-on-inconclusive`. See [`docs/RUNNING.md`](docs/RUNNING.md) for the complete exit-code table and how to interpret each result.

## Directory Layout

```
.
|-- README.md                           (this file)
|-- CONTRIBUTING.md                     (how to add a new sample)
|-- LICENSE                             (Apache-2.0)
|-- ENGINE_PIN                          (the pinned vouchfx engine commit SHA)
|-- docs/
|   |-- RUNNING.md                      (prerequisites, quick start, reading results)
|   |-- custom-runner.md                (consuming Community providers with a custom runner)
|   |-- migrating.md                    (the migration guide: Postman/xUnit/SpecFlow -> vouchfx)
|   `-- validation/                     (dated validation records, historical evidence)
|-- scripts/
|   |-- bootstrap.sh / bootstrap.ps1    (fetch and build the pinned engine)
|   |-- run-sample.sh / run-sample.ps1  (build a sample's image and run its suite)
|   |-- run-migrations.sh / .ps1        (run the three ported migration suites)
|   |-- bump-engine-pin.sh / .ps1       (advance ENGINE_PIN)
|   |-- dotnet-images.properties        (digest-pinned .NET application images)
|   `-- ...                             (site build, runner regression tests, CI helpers)
|-- site/                               (landing page and static inputs for samples.vouchfx.io)
|-- migrations/
|   |-- from-postman/                   (Postman collection -> .e2e.yaml, source + ported + mapping)
|   |-- from-xunit/                     (xUnit integration test -> .e2e.yaml)
|   |-- from-specflow/                  (SpecFlow feature -> .e2e.yaml)
|   `-- README.md                       (the porting philosophy and how to run them)
|-- samples/
|   |-- orders-dotnet/
|   |   |-- app/                        (Dockerfile + ASP.NET Core service)
|   |   |-- tests/orders.e2e.yaml       (the test suite)
|   |   `-- README.md                   (sample documentation)
|   |-- inventory-python/
|   |   |-- app/                        (Dockerfile + FastAPI service)
|   |   |-- tests/inventory.e2e.yaml    (the test suite)
|   |   `-- README.md                   (sample documentation)
|   |-- payments-java/
|   |   |-- app/                        (Dockerfile + Spring Boot service)
|   |   |-- tests/payments.e2e.yaml     (the test suite)
|   |   `-- README.md                   (sample documentation)
|   |-- ledger-jsonrpc/
|   |   |-- app/                        (Dockerfile + Node.js service, dual-role)
|   |   |-- runner/                     (custom runner for Community providers)
|   |   |-- tests/ledger.e2e.yaml       (the test suite)
|   |   `-- README.md                   (sample documentation)
|   |-- orders-dotnet-compose/
|   |   |-- compose.yaml                (user-supplied Compose project; builds the shared orders-dotnet app)
|   |   |-- environment.compose.yaml    (Compose adapter configuration)
|   |   |-- tests/orders.e2e.yaml       (the test suite)
|   |   `-- README.md                   (sample documentation)
|   `-- kafka-mtls/
|       |-- setup.sh / setup.ps1        (generate the certificates before the run)
|       |-- tests/kafka-mtls.e2e.yaml   (the test suite; no app/, infrastructure only)
|       `-- README.md                   (sample documentation)
|-- out/                                (test results: HTML, JUnit XML)
|   `-- (generated after running samples)
`-- .vouchfx-src/                       (pinned engine source, created by bootstrap.sh)
    `-- (generated, not committed)
```

## Key Documents

### This Repository

- **[`README.md`](README.md)** — overview, catalogue, quick start (you are here)
- **[`docs/RUNNING.md`](docs/RUNNING.md)** — prerequisites, how to read results, CI notes
- **[`docs/custom-runner.md`](docs/custom-runner.md)** — the custom-runner recipe for consuming Community providers
- **[`docs/migrating.md`](docs/migrating.md)** — porting Postman / xUnit / SpecFlow assets onto vouchfx, with the three worked examples in [`migrations/`](migrations/)
- **[`CONTRIBUTING.md`](CONTRIBUTING.md)** — how to add a new sample, quality bar, contribution terms
- **Per-sample READMEs:**
  - [`samples/orders-dotnet/README.md`](samples/orders-dotnet/README.md) — ASP.NET Core e2e flow, webhook listener design, database assertions
  - [`samples/orders-dotnet-compose/README.md`](samples/orders-dotnet-compose/README.md) — the same five assertions against a user-supplied Docker Compose environment
  - [`samples/kafka-mtls/README.md`](samples/kafka-mtls/README.md) — infrastructure-only Kafka mutual-TLS round trip and its certificate setup
  - [`samples/inventory-python/README.md`](samples/inventory-python/README.md) — Python/FastAPI, MySQL + Redis + RabbitMQ integration, read-through cache proof
  - [`samples/payments-java/README.md`](samples/payments-java/README.md) — Spring Boot, SQL Server, NATS JetStream, SMTP email capture, stream-ownership design pattern
  - [`samples/ledger-jsonrpc/README.md`](samples/ledger-jsonrpc/README.md) — Node.js JSON-RPC 2.0, custom runner pattern for Community providers, multi-role containers, Kafka producer + consumer coordination

### vouchfx Engine

- **[Engine GitHub Repository](https://github.com/tomas-rampas/vouchfx)** — the system under test
- **[Project Website](https://vouchfx.io/)** — getting started guide, language reference, recipes, and architecture overview
- **[Engine CONTRIBUTING.md](https://github.com/tomas-rampas/vouchfx/blob/main/CONTRIBUTING.md)** — how to write a new provider
- **[Technical Architecture & Blueprint](https://vouchfx.io/01_Technical_Architecture_and_Engineering_Blueprint/)** — the five-layer design, memory model, Aspire integration, verdict taxonomy, provider contract
- **[YAML DSL Specification](https://vouchfx.io/02_YAML_DSL_Specification_and_VSCode_Extension_Design/)** — the `.e2e.yaml` grammar, step families, capture/placeholder syntax

### Related Repositories

- **[vouchfx-providers](https://providers.vouchfx.io/)** — the community provider hub: the registry of community providers and hub-hosted provider source. Providers can earn the maintainer-awarded Vouched badge after rubric review.
- **[vouchfx-telemetry-backend](https://telemetry.vouchfx.io/)** — the optional, self-hostable telemetry aggregation service (aggregate run metadata only, under a privacy allowlist; its site documents what is and is not collected).

## Status

**Samples:** Six reference suites are maintained. The [Samples CI workflow](https://github.com/tomas-rampas/vouchfx-samples/actions/workflows/samples-ci.yml) covers all six suites in the source-engine matrix, including `orders-dotnet-compose`. The installed-CLI matrix covers five suites, including Compose; `ledger-jsonrpc` uses a custom source-based runner. Docker-free runner regressions verify dispatch and failure handling separately.

**Engine consumption:** The default runner targets the engine source commit in [`ENGINE_PIN`](ENGINE_PIN), which can be ahead of the newest published release. Fresh public bootstrap requires that commit to be reachable on GitHub; source pinning and package publication are separate gates. Explicit installed mode validates a separately installed executable and its declared version without building engine source; passing source CI does not establish that an installed candidate works. `ledger-jsonrpc` requires its custom source runner and is rejected in installed mode.

**Documentation:** British English throughout. Samples are living documentation: every `.e2e.yaml` file is a worked example of the YAML DSL, and every sample's README cross-references the engine's architecture blueprint and language reference so authors can verify their understanding against the canonical source.

## Licence

All contributions are made under the [Apache-2.0 licence](LICENSE). By contributing to this repository, you agree your contribution is licensed under Apache-2.0 and you have the right to licence it as such.

The vouchfx engine, the `Vouchfx.Sdk`, and all related documentation are also Apache-2.0 licensed, as are all provider tiers in the vouchfx-providers community hub.

---

**Questions?** Open an issue here for questions about samples or running the tests. For questions about the engine itself, vouchfx providers, or the DSL, see the [engine repository](https://github.com/tomas-rampas/vouchfx). Visit the [project website](https://vouchfx.io/) for getting-started guides and architecture documentation.

**Ready to contribute a sample?** Read [`CONTRIBUTING.md`](CONTRIBUTING.md) — we welcome real-world examples that showcase new technology pairings or integration patterns.
