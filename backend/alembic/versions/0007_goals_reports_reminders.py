"""Add a target score to study plans, learner reports of wrong AI content, and one reminder per day.

Revision ID: 0007_goals_reports_reminders
Revises: 0006_ai_model_kind
"""

from __future__ import annotations

from alembic import op


revision = "0007_goals_reports_reminders"
down_revision = "0006_ai_model_kind"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute(
        """
        ALTER TABLE public.study_plans
            ADD COLUMN IF NOT EXISTS target_score numeric(3,1) CHECK (target_score BETWEEN 1 AND 10);

        CREATE TABLE IF NOT EXISTS public.content_reports (
            id bigserial PRIMARY KEY,
            user_id bigint NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
            content_type varchar(20) NOT NULL CHECK (content_type IN ('QUESTION', 'MESSAGE', 'FLASHCARD')),
            content_id bigint NOT NULL,
            content text NOT NULL,
            reason text NOT NULL,
            created_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
            CONSTRAINT uq_content_reports_user_content UNIQUE (user_id, content_type, content_id)
        );

        CREATE UNIQUE INDEX IF NOT EXISTS ux_notifications_daily_reminder
        ON public.notifications (user_id, (payload ->> 'date')) WHERE notification_type = 'DAILY_REMINDER';
        """
    )


def downgrade() -> None:
    op.execute(
        """
        DROP INDEX IF EXISTS public.ux_notifications_daily_reminder;
        DROP TABLE IF EXISTS public.content_reports;
        ALTER TABLE public.study_plans DROP COLUMN IF EXISTS target_score;
        """
    )
