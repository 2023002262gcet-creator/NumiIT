"""Drop legacy otp_records table and ensure app_settings table exists.

Revision ID: 20261224_0002
Revises: 20261128_0001
Create Date: 2026-12-24 00:00:00.000000
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "20261224_0002"
down_revision: Union[str, None] = "20261128_0001"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)
    if inspector.has_table("otp_records"):
        op.drop_table("otp_records")
    if not inspector.has_table("app_settings"):
        op.create_table(
            "app_settings",
            sa.Column("key", sa.String(length=100), nullable=False),
            sa.Column("value", sa.String(length=255), nullable=False),
            sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
            sa.PrimaryKeyConstraint("key"),
        )
        op.create_index(op.f("ix_app_settings_key"), "app_settings", ["key"], unique=False)


def downgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)
    if inspector.has_table("app_settings"):
        indexes = {idx["name"] for idx in inspector.get_indexes("app_settings")}
        idx_name = op.f("ix_app_settings_key")
        if idx_name in indexes:
            op.drop_index(idx_name, table_name="app_settings")
        op.drop_table("app_settings")
    if not inspector.has_table("otp_records"):
        op.create_table(
            "otp_records",
            sa.Column("mobile_number", sa.String(length=20), nullable=False),
            sa.Column("code_hash", sa.String(length=128), nullable=False),
            sa.Column("created_at", sa.Float(), nullable=False),
            sa.Column("expires_at", sa.Float(), nullable=False),
            sa.Column("attempts", sa.Integer(), nullable=False),
            sa.Column("last_sent_at", sa.Float(), nullable=False),
            sa.PrimaryKeyConstraint("mobile_number"),
        )
