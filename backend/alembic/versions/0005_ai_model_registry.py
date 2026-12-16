"""Record AI datasets, trained models, their evaluations and training curves.

Revision ID: 0005_ai_model_registry
Revises: 0004_quiz_v5_generation_mode
"""

from __future__ import annotations

from alembic import op


revision = "0005_ai_model_registry"
down_revision = "0004_quiz_v5_generation_mode"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute(
        """
        CREATE TABLE IF NOT EXISTS public.ai_dataset_versions (
            id bigserial PRIMARY KEY,
            name varchar(200) NOT NULL,
            source_url text NOT NULL,
            license varchar(100) NOT NULL,
            checksum varchar(200) NOT NULL UNIQUE,
            stats jsonb NOT NULL DEFAULT '{}'::jsonb,
            created_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP
        );

        CREATE TABLE IF NOT EXISTS public.ai_model_versions (
            id bigserial PRIMARY KEY,
            dataset_version_id bigint NOT NULL REFERENCES public.ai_dataset_versions(id),
            name varchar(200) NOT NULL,
            algorithm varchar(100) NOT NULL,
            file_sha256 char(64) NOT NULL UNIQUE,
            file_path text NOT NULL,
            config jsonb NOT NULL DEFAULT '{}'::jsonb,
            is_active boolean NOT NULL DEFAULT FALSE,
            installed_at timestamptz,
            created_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP
        );

        -- At most one model is served at a time.
        CREATE UNIQUE INDEX IF NOT EXISTS ux_ai_model_versions_active
        ON public.ai_model_versions (is_active) WHERE is_active;

        CREATE TABLE IF NOT EXISTS public.ai_model_evaluations (
            id bigserial PRIMARY KEY,
            model_version_id bigint NOT NULL REFERENCES public.ai_model_versions(id) ON DELETE CASCADE,
            split varchar(20) NOT NULL,
            subset varchar(20) NOT NULL,
            compared_model varchar(100) NOT NULL,
            seed integer,
            auc numeric(8,6) NOT NULL,
            accuracy numeric(8,6) NOT NULL,
            f1 numeric(8,6) NOT NULL,
            log_loss numeric(10,6) NOT NULL,
            ece numeric(8,6) NOT NULL
        );

        CREATE INDEX IF NOT EXISTS ix_ai_model_evaluations_model
        ON public.ai_model_evaluations (model_version_id);

        CREATE TABLE IF NOT EXISTS public.ai_training_epochs (
            model_version_id bigint NOT NULL REFERENCES public.ai_model_versions(id) ON DELETE CASCADE,
            seed integer NOT NULL,
            epoch integer NOT NULL,
            train_log_loss numeric(10,6) NOT NULL,
            val_log_loss numeric(10,6) NOT NULL,
            val_auc numeric(8,6) NOT NULL,
            PRIMARY KEY (model_version_id, seed, epoch)
        );
        """
    )


def downgrade() -> None:
    op.execute(
        """
        DROP TABLE IF EXISTS public.ai_training_epochs;
        DROP TABLE IF EXISTS public.ai_model_evaluations;
        DROP TABLE IF EXISTS public.ai_model_versions;
        DROP TABLE IF EXISTS public.ai_dataset_versions;
        """
    )
