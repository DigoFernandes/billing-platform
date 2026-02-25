# billing-platform — Product Overview

## Product vision

SaaS Billing Platform with core modules: Customers, Plans, Subscriptions, Invoices, Payments, and Audit. Optional extensions: Webhooks and Messaging.

## Scope (high level)

- Customers: customer registry and lifecycle (active/suspended)
- Plans: catalog of billable plans (pricing, billing period, trials)
- Subscriptions: customer enrollment into plans with lifecycle management
- Invoices: billing artifacts generated per subscription period
- Payments: simulated payment processing with idempotency guarantees
- Audit: append-only event log for critical business actions
- Optional: messaging/webhooks for integrations

## Project standards (global rules)

- Identifiers: UUID
- Date/time: `timestamptz` stored in UTC
- Error handling: standardized JSON payload via `@RestControllerAdvice`
- Authentication/authorization: JWT + RBAC (`ADMIN` / `BILLING` / `READONLY`)
- Database: PostgreSQL with Flyway (all schema changes via migrations)
- Testing strategy:
    - Unit tests (services)
    - Integration tests (controllers + PostgreSQL via Testcontainers)
- Local run workflow: `docker compose up -d` + `mvn test` + `mvn spring-boot:run`

## Recommended implementation order

- Setup + Shared
- Customers
- Plans
- Subscriptions + billing cycle runner
- Invoices
- Payments + idempotency
- Audit log
- Security
- Observability + CI
- (Optional) RabbitMQ + Webhooks