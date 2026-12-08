"""Regression tests for Redis 5 compatible driver discovery."""

import unittest
from unittest.mock import AsyncMock, patch

from app.api.v1.rider import nearby_drivers
from app.core.redis import DRIVER_GEO_INDEX_KEY, find_nearby_drivers


class NearbyDiscoveryTests(unittest.IsolatedAsyncioTestCase):
    async def test_matching_search_requests_distances_in_meters(self):
        redis = AsyncMock()
        redis.execute_command.return_value = []
        await find_nearby_drivers(redis, 75.0, 26.0, 1000, 50, with_distance=True)
        redis.execute_command.assert_awaited_once_with(
            "GEORADIUS", DRIVER_GEO_INDEX_KEY, 75.0, 26.0, 1000, "m",
            "WITHDIST", "WITHCOORD", "ASC", "COUNT", 50,
        )

    async def test_discovery_returns_available_driver(self):
        redis = AsyncMock()
        redis.execute_command.return_value = [["driver-id", ["75.0", "26.0"]]]
        redis.mget.return_value = ['{"status":"available"}']
        with patch("app.api.v1.rider.get_redis", return_value=redis), patch(
            "app.api.v1.rider.get_authenticated_claims",
            new=AsyncMock(return_value={"roles": ["rider"]}),
        ):
            response = await nearby_drivers(
                None, latitude=26.0, longitude=75.0,
                radius_meters=1500, limit=20, session=None,
            )
        self.assertEqual(len(response.drivers), 1)
        self.assertEqual(response.drivers[0].driver_id, "driver-id")
        self.assertEqual(response.drivers[0].latitude, 26.0)


if __name__ == "__main__":
    unittest.main()
