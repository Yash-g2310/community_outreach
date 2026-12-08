"""Redis access for ephemeral real-time driver availability."""

from functools import lru_cache

from redis.asyncio import Redis

from app.core.config import get_settings


DRIVER_GEO_INDEX_KEY = "drivers:available:geo"


def driver_state_key(driver_id: str) -> str:
    return f"driver:state:{driver_id}"


async def find_nearby_drivers(
    redis: Redis, longitude: float, latitude: float, radius_meters: int,
    limit: int, *, with_distance: bool = False,
) -> list:
    """Search the driver index using a command supported by Redis 5 and later."""
    options = ["WITHDIST"] if with_distance else []
    options.extend(["WITHCOORD", "ASC", "COUNT", limit])
    return await redis.execute_command(
        "GEORADIUS", DRIVER_GEO_INDEX_KEY, longitude, latitude,
        radius_meters, "m", *options,
    )


@lru_cache
def get_redis() -> Redis:
    """Create the shared async Redis client after REDIS_URL is configured."""

    return Redis.from_url(get_settings().require_redis_url(), decode_responses=True)
