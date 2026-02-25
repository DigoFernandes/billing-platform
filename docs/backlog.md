# billing-platform — Backlog

## Epic 0 — Setup & Developer Experience

### 0.1 Spring Boot bootstrap

**Deliverables**
- Maven project (Java 17)
- Dependencies: Web, Validation, Data JPA, Flyway, PostgreSQL, Actuator, springdoc-openapi

**Acceptance criteria**
- Application runs on `localhost:8080`
- Swagger UI available
- Actuator health endpoint available

### 0.2 Docker Compose (PostgreSQL)

**Deliverables**
- `docker-compose.yml` with PostgreSQL + persistent volume + healthcheck

**Acceptance criteria**
- `docker compose up -d` starts PostgreSQL successfully
- Application connects to the database

### 0.3 Profiles configuration

**Deliverables**
- `application.yml` with:
    - `dev` profile (Docker Compose)
    - `test` profile (Testcontainers-friendly)
- Standard logging configuration

**Acceptance criteria**
- Runs in `dev` without manual adjustments
- Tests do not depend on a locally installed database

---

## Epic 1 — Shared (enterprise-grade cross-cutting concerns)

### 1.1 Standardized error handling

**Deliverables**
- `@RestControllerAdvice`
- Exceptions:
    - `NotFoundException`
    - `ConflictException`
    - `BusinessRuleException`
    - `UnauthorizedException` (if needed)
- Bean Validation errors mapped to HTTP 400

**Acceptance criteria**
- All errors return a consistent JSON structure (status/message/path/timestamp)

### 1.2 Standard pagination and sorting

**Deliverables**
- Pageable-based listing pattern
- Endpoint convention: `GET /resource?page=&size=&sort=`

**Acceptance criteria**
- Customers/Plans listing endpoints support pagination and sorting

### 1.3 Timestamp auditing

**Deliverables**
- `createdAt`, `updatedAt` for entities (via JPA auditing or database-managed approach)

**Acceptance criteria**
- Timestamps are consistently updated in the main workflows

---

## Epic 2 — Customers

### 2.1 Model + migration

**Deliverables**
- `customers` table
- Unique index on `email`
- Fields: `id` (UUID), `name`, `email`, `document` (optional), `status` (ACTIVE/SUSPENDED), `createdAt`, `updatedAt`

**Acceptance criteria**
- Flyway creates the table
- Uniqueness constraint is enforced

### 2.2 Create customer

**Endpoint**
- `POST /customers`

**Rules**
- Email must be unique
- Validation: non-empty `name`, valid `email`

**Acceptance criteria**
- 201 with response payload
- 409 when email already exists

### 2.3 Get customer

**Endpoint**
- `GET /customers/{id}`

**Acceptance criteria**
- 200 with response payload
- 404 when not found

### 2.4 List customers

**Endpoint**
- `GET /customers`

**Acceptance criteria**
- Pagination and sorting work as expected

### 2.5 Suspend customer

**Endpoint**
- `PATCH /customers/{id}/suspend`

**Rules**
- Suspended customers cannot create subscriptions (validated in Subscriptions epic)

**Acceptance criteria**
- 200 with updated customer payload
- 404 when not found

### 2.6 Tests

- Unit: `CustomerService`
- Integration: controller + PostgreSQL via Testcontainers (create + unique + get)

---

## Epic 3 — Plans

### 3.1 Model + migration

**Deliverables**
- `plans` table
- Unique index on `code`
- Fields: `id` (UUID), `code`, `name`, `priceCents`, `currency`, `billingPeriod` (MONTHLY/YEARLY), `trialDays`, `status` (ACTIVE/INACTIVE), `createdAt`, `updatedAt`

**Rules**
- `priceCents > 0`
- `trialDays` in range 0..30

### 3.2 Create plan

**Endpoint**
- `POST /plans` (ADMIN)

**Acceptance criteria**
- 201 created
- 400 for validation failures
- 409 when code already exists

### 3.3 List/get plan

- `GET /plans`
- `GET /plans/{id}`

### 3.4 Deactivate plan

**Endpoint**
- `PATCH /plans/{id}/deactivate`

**Rule**
- INACTIVE plans cannot be used for new subscriptions

### 3.5 Tests

- Unit: `PlanService`
- Integration: controller + PostgreSQL via Testcontainers

---

## Epic 4 — Subscriptions

### 4.1 Model + migration

**Deliverables**
- `subscriptions` table
- Foreign keys to customers and plans
- Fields:
    - `id` (UUID)
    - `customer_id`, `plan_id`
    - `status` (TRIALING/ACTIVE/PAST_DUE/CANCELED)
    - `startDate`, `currentPeriodStart`, `currentPeriodEnd`
    - `cancelAtPeriodEnd`, `canceledAt`
    - `createdAt`, `updatedAt`

### 4.2 Create subscription

**Endpoint**
- `POST /subscriptions` (BILLING/ADMIN)

**Request**
- `customerId`, `planCode` (or `planId`)

**Rules**
- Customer exists and is ACTIVE
- Plan exists and is ACTIVE
- A customer may have at most one subscription in TRIALING/ACTIVE/PAST_DUE
- Trial rules:
    - if `trialDays > 0`: status TRIALING, `currentPeriodEnd = now + trialDays`, no invoice generated
    - if `trialDays = 0`: status ACTIVE, `currentPeriodEnd = now + 1 month/year`, generate an OPEN invoice

**Acceptance criteria**
- 201 with subscription payload
- 409 when customer already has an active/trialing/past-due subscription
- 409 (or 422; define and document) when customer is suspended or plan is inactive

### 4.3 Get subscription

- `GET /subscriptions/{id}`

### 4.4 List subscriptions (by customer)

- `GET /customers/{id}/subscriptions`

### 4.5 Cancel subscription

**Endpoint**
- `POST /subscriptions/{id}/cancel`

**Request**
- `{ "mode": "IMMEDIATE" | "PERIOD_END" }`

**Rules**
- IMMEDIATE: status CANCELED, `canceledAt = now`, `cancelAtPeriodEnd = false`
- PERIOD_END: `cancelAtPeriodEnd = true` (subscription remains active until period transition)

### 4.6 Billing cycle runner (admin) — scheduler simulation

**Endpoint**
- `POST /admin/billing/run-cycle?date=...` (optional date parameter)

**Rules**
- If subscription ACTIVE and `now >= currentPeriodEnd`: renew period and generate invoice
- If subscription TRIALING and trial ended:
    - transition to ACTIVE
    - start billing period
    - generate OPEN invoice
- If `cancelAtPeriodEnd = true` and period transitioned: cancel

### 4.7 Tests

- Unit: creation rules (trial vs active), cancellation, billing cycle transitions
- Integration: endpoints + PostgreSQL via Testcontainers

---

## Epic 5 — Invoices (Billing)

### 5.1 Model + migration

**Deliverables**
- `invoices` table
- Fields:
    - `id` (UUID)
    - `subscription_id`
    - `number` (unique string, e.g. `2026-000001`)
    - `periodStart`, `periodEnd`
    - `amountCents`, `currency`
    - `status` (OPEN/PAID/VOID/UNCOLLECTIBLE)
    - `dueDate`, `paidAt`
    - `createdAt`, `updatedAt`

**Rules**
- `dueDate = periodStart + 7 days` (configurable)
- Generated invoices start in OPEN status

### 5.2 Invoice generation (via SubscriptionService)

**Rules**
- Amount equals `plan.priceCents` (no proration initially)
- Enforce one invoice per subscription per period

### 5.3 Get invoice

- `GET /invoices/{id}`
- `GET /subscriptions/{id}/invoices`

### 5.4 Mark overdue / uncollectible (admin)

**Endpoints**
- `POST /admin/invoices/mark-overdue`
- `POST /admin/invoices/mark-uncollectible`

**Rules**
- If invoice OPEN and `now > dueDate`:
    - set subscription to PAST_DUE (if not already)
- If invoice OPEN and overdue for 15 days:
    - invoice -> UNCOLLECTIBLE
    - Decide and document subscription behavior (recommended: cancel to simplify lifecycle)

### 5.5 Tests

- Unit: generation, overdue, uncollectible
- Integration: generation via billing cycle runner

---

## Epic 6 — Payments (idempotency)

### 6.1 Model + migration

**Deliverables**
- `payments` table
- Fields:
    - `id` (UUID)
    - `invoice_id`
    - `idempotencyKey` (unique per invoice)
    - `method` (PIX/CREDIT_CARD/BOLETO)
    - `status` (PENDING/CONFIRMED/FAILED)
    - `amountCents`
    - `createdAt`, `confirmedAt`
    - `failureReason`

### 6.2 Pay invoice (simulated)

**Endpoint**
- `POST /invoices/{id}/payments`

**Request**
- `idempotencyKey`, `method`

**Rules**
- Only allowed for OPEN invoices
- If the same idempotency key is reused for the same invoice:
    - return the existing payment (200) and do not create a new one
- On CONFIRMED:
    - invoice -> PAID and set `paidAt`
    - subscription PAST_DUE -> ACTIVE
    - create an audit log entry

### 6.3 Tests

- Unit: idempotency, state transitions
- Integration: repeat calls with the same key do not create duplicates

---

## Epic 7 — Audit Log

### 7.1 Model + migration

- `audit_logs`: `id`, `actor`, `action`, `entityType`, `entityId`, `metadata` (jsonb), `createdAt`

### 7.2 Log critical service events

- Create subscription
- Cancel subscription
- Invoice generated
- Payment confirmed
- Invoice marked uncollectible

### 7.3 Query endpoint

- `GET /audit-logs?entityType=&entityId=`

---

## Epic 8 — Security (JWT + RBAC)

### 8.1 Login and JWT

- Start with in-memory users (ADMIN/BILLING/READONLY)
- `POST /auth/login` returns a token

### 8.2 Protect endpoints (RBAC)

Suggested policy:

- Customers:
    - POST/PATCH: ADMIN
    - GET/LIST: READONLY/BILLING/ADMIN
- Plans:
    - POST/PATCH: ADMIN
    - GET: any authenticated role
- Billing:
    - payments: BILLING/ADMIN
    - billing cycle runner: ADMIN
- Audit logs: ADMIN

### 8.3 Security tests

- 401 without token
- 403 with insufficient role

---

## Epic 9 — Observability & Quality

### 9.1 Actuator

- `health`, `info`, `metrics`

### 9.2 Correlation ID

- Filter that propagates `X-Correlation-Id`
- Log pattern includes correlation id

### 9.3 CI (GitHub Actions)

- Build + test
- Maven cache
- Publish test report (optional)

### 9.4 Optional quality gates

- JaCoCo
- SpotBugs or Checkstyle

---

## Epic 10 (Optional) — RabbitMQ + Webhooks

### 10.1 Docker Compose (RabbitMQ)

- RabbitMQ + management UI

### 10.2 INVOICE_PAID event

- Publish an event when a payment is confirmed
- Consumer triggers webhook delivery

### 10.3 Webhook endpoints

- CRUD: `POST /webhooks/endpoints`, `GET /webhooks/endpoints`
- Secret + HMAC signature
- Retries (e.g., 3 attempts)