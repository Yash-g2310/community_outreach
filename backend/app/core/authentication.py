"""Shared HTTP and WebSocket authentication helpers."""

from datetime import datetime, timezone
from uuid import UUID

from fastapi import HTTPException, Request, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import decode_access_token
from app.db.models.identity import AuthSession, User


def bearer_token(value: str | None) -> str | None:
    if value and value.lower().startswith("bearer "):
        return value[7:].strip()
    return None


async def validated_claims(token: str, session: AsyncSession) -> dict[str, object]:
    claims = decode_access_token(token)
    auth_session = await session.get(AuthSession, UUID(str(claims["sid"])))
    user = await session.get(User, UUID(str(claims["sub"])))
    if auth_session is None or auth_session.revoked_at is not None or auth_session.expires_at <= datetime.now(timezone.utc) or user is None or user.status != "active":
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Session is no longer active")
    return claims


async def get_authenticated_claims(request: Request, session: AsyncSession) -> dict[str, object]:
    """Authenticate an HTTP request against its bearer token and session."""

    token = bearer_token(request.headers.get("Authorization"))
    if not token:
        raise HTTPException(status_code=401, detail="Bearer access token is required")
    return await validated_claims(token, session)
