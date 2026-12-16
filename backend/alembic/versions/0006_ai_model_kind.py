"""Let each kind of AI model have its own active version, and store metrics that are not about knowledge tracing.

Revision ID: 0006_ai_model_kind
Revises: 0005_ai_model_registry
"""

from __future__ import annotations

from alembic import op


revision = "0006_ai_model_kind"
down_revision = "0005_ai_model_registry"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute(
        """
        ALTER TABLE public.ai_model_versions
            ADD COLUMN IF NOT EXISTS kind varchar(50) NOT NULL DEFAULT 'knowledge_tracing',
            ADD COLUMN IF NOT EXISTS metrics jsonb NOT NULL DEFAULT '{}'::jsonb;
        DROP INDEX IF EXISTS public.ux_ai_model_versions_active;
        CREATE UNIQUE INDEX ux_ai_model_versions_active
        ON public.ai_model_versions (kind) WHERE is_active;
        """
    )


def downgrade() -> None:
    op.execute(
        """
        DELETE FROM public.ai_model_versions WHERE kind <> 'knowledge_tracing';
        DROP INDEX IF EXISTS public.ux_ai_model_versions_active;
        ALTER TABLE public.ai_model_versions DROP COLUMN IF EXISTS metrics, DROP COLUMN IF EXISTS kind;
        CREATE UNIQUE INDEX ux_ai_model_versions_active
        ON public.ai_model_versions (is_active) WHERE is_active;
        """
    )
