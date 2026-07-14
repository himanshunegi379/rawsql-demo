-- Licensing Platform Database Schema
-- Target: PostgreSQL 16+
-- Generated: 2026-07-14

BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- =========================================================
-- Utility trigger for updated_at
-- =========================================================

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- =========================================================
-- Companies / Tenants
-- =========================================================

CREATE TABLE company (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(200) NOT NULL,
    slug VARCHAR(100) NOT NULL UNIQUE,
    status VARCHAR(30) NOT NULL DEFAULT 'active',
    access_wall_mode VARCHAR(30) NOT NULL DEFAULT 'disabled',
    data_residency VARCHAR(50),
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT company_status_check
        CHECK (status IN ('active', 'inactive', 'suspended', 'deleted')),

    CONSTRAINT company_access_wall_mode_check
        CHECK (access_wall_mode IN ('disabled', 'allowlist', 'denylist'))
);

CREATE INDEX idx_company_status ON company(status);

CREATE TRIGGER trg_company_updated_at
BEFORE UPDATE ON company
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- =========================================================
-- Platform Admin Users
-- =========================================================

CREATE TABLE platform_admin_user (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email VARCHAR(320) NOT NULL UNIQUE,
    full_name VARCHAR(200),
    password_hash TEXT NOT NULL,
    role VARCHAR(30) NOT NULL DEFAULT 'admin',
    status VARCHAR(30) NOT NULL DEFAULT 'active',
    last_login_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT platform_admin_role_check
        CHECK (role IN ('super_admin', 'admin', 'support', 'auditor')),

    CONSTRAINT platform_admin_status_check
        CHECK (status IN ('active', 'inactive', 'suspended'))
);

CREATE TRIGGER trg_platform_admin_user_updated_at
BEFORE UPDATE ON platform_admin_user
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- =========================================================
-- Company Users
-- =========================================================

CREATE TABLE company_user (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES company(id) ON DELETE CASCADE,
    email VARCHAR(320) NOT NULL,
    full_name VARCHAR(200),
    password_hash TEXT NOT NULL,
    role VARCHAR(30) NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'active',
    last_login_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT company_user_role_check
        CHECK (role IN ('owner', 'admin', 'auditor', 'developer')),

    CONSTRAINT company_user_status_check
        CHECK (status IN ('active', 'invited', 'inactive', 'suspended')),

    CONSTRAINT company_user_email_unique
        UNIQUE (company_id, email)
);

CREATE INDEX idx_company_user_company_id ON company_user(company_id);
CREATE INDEX idx_company_user_email ON company_user(email);
CREATE INDEX idx_company_user_status ON company_user(company_id, status);

CREATE TRIGGER trg_company_user_updated_at
BEFORE UPDATE ON company_user
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- =========================================================
-- API Keys
-- =========================================================

CREATE TABLE api_key (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES company(id) ON DELETE CASCADE,
    name VARCHAR(150) NOT NULL,
    key_prefix VARCHAR(20) NOT NULL,
    key_hash TEXT NOT NULL UNIQUE,
    status VARCHAR(30) NOT NULL DEFAULT 'active',
    expires_at TIMESTAMPTZ,
    last_used_at TIMESTAMPTZ,
    created_by UUID REFERENCES company_user(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    revoked_at TIMESTAMPTZ,

    CONSTRAINT api_key_status_check
        CHECK (status IN ('active', 'revoked', 'expired')),

    CONSTRAINT api_key_name_unique
        UNIQUE (company_id, name)
);

CREATE INDEX idx_api_key_company_id ON api_key(company_id);
CREATE INDEX idx_api_key_prefix ON api_key(key_prefix);
CREATE INDEX idx_api_key_status ON api_key(company_id, status);

-- =========================================================
-- Products
-- =========================================================

CREATE TABLE product (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(100) NOT NULL UNIQUE,
    name VARCHAR(200) NOT NULL,
    description TEXT,
    status VARCHAR(30) NOT NULL DEFAULT 'active',
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT product_status_check
        CHECK (status IN ('active', 'inactive', 'deprecated'))
);

CREATE INDEX idx_product_status ON product(status);

CREATE TRIGGER trg_product_updated_at
BEFORE UPDATE ON product
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- =========================================================
-- License Plans
-- =========================================================

CREATE TABLE license_plan (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id UUID NOT NULL REFERENCES product(id) ON DELETE CASCADE,
    code VARCHAR(100) NOT NULL,
    name VARCHAR(200) NOT NULL,
    description TEXT,
    billing_period VARCHAR(30) NOT NULL DEFAULT 'monthly',
    price_amount NUMERIC(14, 2) NOT NULL DEFAULT 0,
    currency CHAR(3) NOT NULL DEFAULT 'USD',
    status VARCHAR(30) NOT NULL DEFAULT 'active',
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT license_plan_billing_period_check
        CHECK (billing_period IN ('monthly', 'quarterly', 'yearly', 'one_time', 'custom')),

    CONSTRAINT license_plan_status_check
        CHECK (status IN ('active', 'inactive', 'deprecated')),

    CONSTRAINT license_plan_price_check
        CHECK (price_amount >= 0),

    CONSTRAINT license_plan_code_unique
        UNIQUE (product_id, code)
);

CREATE INDEX idx_license_plan_product_id ON license_plan(product_id);
CREATE INDEX idx_license_plan_status ON license_plan(product_id, status);

CREATE TRIGGER trg_license_plan_updated_at
BEFORE UPDATE ON license_plan
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- =========================================================
-- Licenses
-- =========================================================

CREATE TABLE license (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES company(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES product(id) ON DELETE RESTRICT,
    license_plan_id UUID REFERENCES license_plan(id) ON DELETE SET NULL,
    license_key_hash TEXT UNIQUE,
    status VARCHAR(30) NOT NULL DEFAULT 'pending',
    starts_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMPTZ,
    suspended_at TIMESTAMPTZ,
    cancelled_at TIMESTAMPTZ,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT license_status_check
        CHECK (status IN ('pending', 'active', 'expired', 'suspended', 'cancelled')),

    CONSTRAINT license_date_check
        CHECK (expires_at IS NULL OR expires_at > starts_at)
);

CREATE INDEX idx_license_company_id ON license(company_id);
CREATE INDEX idx_license_product_id ON license(product_id);
CREATE INDEX idx_license_plan_id ON license(license_plan_id);
CREATE INDEX idx_license_status ON license(company_id, status);
CREATE INDEX idx_license_expiry ON license(expires_at)
    WHERE expires_at IS NOT NULL;

CREATE TRIGGER trg_license_updated_at
BEFORE UPDATE ON license
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- =========================================================
-- Entitlements
-- =========================================================

CREATE TABLE entitlement (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    license_id UUID NOT NULL REFERENCES license(id) ON DELETE CASCADE,
    key VARCHAR(150) NOT NULL,
    value_type VARCHAR(30) NOT NULL,
    value JSONB NOT NULL,
    enforcement_mode VARCHAR(30) NOT NULL DEFAULT 'hard',
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT entitlement_value_type_check
        CHECK (value_type IN ('boolean', 'integer', 'decimal', 'string', 'json')),

    CONSTRAINT entitlement_enforcement_mode_check
        CHECK (enforcement_mode IN ('hard', 'soft', 'informational')),

    CONSTRAINT entitlement_key_unique
        UNIQUE (license_id, key)
);

CREATE INDEX idx_entitlement_license_id ON entitlement(license_id);
CREATE INDEX idx_entitlement_key ON entitlement(key);

CREATE TRIGGER trg_entitlement_updated_at
BEFORE UPDATE ON entitlement
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- =========================================================
-- Usage Events
-- =========================================================

CREATE TABLE usage_event (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES company(id) ON DELETE CASCADE,
    license_id UUID REFERENCES license(id) ON DELETE SET NULL,
    product_id UUID NOT NULL REFERENCES product(id) ON DELETE RESTRICT,
    api_key_id UUID REFERENCES api_key(id) ON DELETE SET NULL,
    event_type VARCHAR(100) NOT NULL,
    quantity NUMERIC(20, 6) NOT NULL DEFAULT 1,
    idempotency_key VARCHAR(200),
    occurred_at TIMESTAMPTZ NOT NULL,
    received_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,

    CONSTRAINT usage_event_quantity_check
        CHECK (quantity >= 0),

    CONSTRAINT usage_event_idempotency_unique
        UNIQUE (company_id, idempotency_key)
);

CREATE INDEX idx_usage_event_company_time
    ON usage_event(company_id, occurred_at DESC);

CREATE INDEX idx_usage_event_license_time
    ON usage_event(license_id, occurred_at DESC);

CREATE INDEX idx_usage_event_product_time
    ON usage_event(product_id, occurred_at DESC);

CREATE INDEX idx_usage_event_type
    ON usage_event(company_id, event_type);

CREATE INDEX idx_usage_event_metadata
    ON usage_event USING GIN(metadata);

-- =========================================================
-- Audit Logs
-- =========================================================

CREATE TABLE audit_log (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID REFERENCES company(id) ON DELETE SET NULL,
    actor_type VARCHAR(30) NOT NULL,
    actor_id UUID,
    action VARCHAR(150) NOT NULL,
    entity_type VARCHAR(100),
    entity_id UUID,
    request_id VARCHAR(100),
    ip_address INET,
    user_agent TEXT,
    before_data JSONB,
    after_data JSONB,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT audit_log_actor_type_check
        CHECK (actor_type IN ('platform_admin', 'company_user', 'api_key', 'system'))
);

CREATE INDEX idx_audit_log_company_time
    ON audit_log(company_id, created_at DESC);

CREATE INDEX idx_audit_log_actor
    ON audit_log(actor_type, actor_id);

CREATE INDEX idx_audit_log_entity
    ON audit_log(entity_type, entity_id);

CREATE INDEX idx_audit_log_action
    ON audit_log(action);

CREATE INDEX idx_audit_log_request_id
    ON audit_log(request_id);

CREATE INDEX idx_audit_log_metadata
    ON audit_log USING GIN(metadata);

COMMIT;
