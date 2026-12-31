# NT-MMS Multi-Tenant Provisioning & Onboarding Guide

## Overview

NT-MMS uses a **centralized, zero-auth-database multi-tenant architecture** capable of serving **100+ client SQL Server databases** from a single Render backend service.

- **Single Source of Truth:** [TenantRegistry.cs](../backend/Config/TenantRegistry.cs) defines all connected client databases (`TenantId`, `Server`, `Port`, `Database`, `DbUser`, `DbPasswordEnvVar`) and their centrally managed user accounts (1 Default Admin + N Standard Users per tenant).
- **Zero SQL Passwords in Git:** Every SQL Server password is read strictly from a Render environment variable (e.g., `DB_PASS_CMC`, `DB_PASS_MEERA`, `DB_PASS_LWHL`).
- **Zero Manual SQL Scripts:** You never need to run authentication SQL scripts inside a client database. Per-tenant RBAC tables (`Roles`, `Modules`, `Actions`, `RolePermissions`, `PermissionAuditLog`, `TenantUserAssignments`) are automatically bootstrapped once per tenant by `TenantRbacBootstrapper`.
- **Locked-Down Credentials:** Users cannot change passwords, self-register, create users, or delete users. Each tenant's single Default Admin manages Roles & Permission Matrix assignments exclusively for their own tenant's standard users.

---

## Adding a New Client Database (#4 .. #100)

### 1. Generate BCrypt Password Hashes (Work Factor 11)
From the project root:

```bash
dotnet run --project backend/MMSERP.Api.csproj -- --hash-password "YourStrongPassword#2026"
```

*(Minimum 10 characters. Run once per user to get a ready-to-paste `$2a$11$...` hash.)*

### 2. Add the Tenant Entry in `backend/Config/TenantRegistry.cs`
Add one `TenantDefinition` block with a unique `TenantId`, unique `DbPasswordEnvVar` (e.g., `"DB_PASS_CLIENT4"`), and globally unique usernames (1 Default Admin with `IsAdmin = true`, plus standard users with `IsAdmin = false`).

### 3. Add the SQL Password on Render
In **Render Dashboard → Web Service → Environment**, add:
- Key: `DB_PASS_CLIENT4`
- Value: `<client SQL Server password>`

*(For local development only, add the key to gitignored `backend/appsettings.Local.json`.)*

### 4. Deploy & Verify
1. Push to `main` so Render redeploys.
2. Check public liveness: `GET /api/health` → `{ "status": "Healthy", "mode": "MultiTenant", "totalTenants": N, "configuredTenants": N }`.
3. Log in with the new tenant's credentials (`POST /api/auth/login`) and verify `GET /api/health/tenant` confirms the exact target database name and latency.

---

## Disabling a Tenant or Rotating a User Password

- **Instant Tenant Kill-Switch:** Set `IsActive = false` on the tenant in `TenantRegistry.cs` and redeploy — all active JWTs and refresh tokens for that tenant are immediately rejected (`401`).
- **Instant Password Rotation:** Replace the user's `PasswordHash` in `TenantRegistry.cs` and redeploy — because JWTs embed a `pwdVer` fingerprint of the hash, all old access and refresh tokens for that user are immediately invalidated.
