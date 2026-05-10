"""
Vehicle Telemetry Simulator for Azure Event Hubs

Generates realistic IoT telemetry events from a simulated fleet of vehicles
and sends them to Azure Event Hubs for real-time processing.

Usage:
    export EVENT_HUB_CONNECTION_STRING="<your-connection-string>"
    export EVENT_HUB_NAME="evh-vehicle-telemetry"
    python vehicle_telemetry_producer.py --vehicles 10 --interval 5
"""

import argparse
import json
import os
import random
import sys
import time
from datetime import datetime, timezone

from azure.eventhub import EventHubProducerClient, EventData


# Predefined routes with waypoints (lat, lon)
ROUTES = {
    "RT-NYC-BOS-01": [
        (40.7128, -74.0060),   # New York
        (41.0534, -73.5387),   # Stamford
        (41.3083, -72.9279),   # New Haven
        (41.7658, -72.6734),   # Hartford
        (42.1015, -72.5898),   # Springfield
        (42.3601, -71.0589),   # Boston
    ],
    "RT-NYC-PHI-01": [
        (40.7128, -74.0060),   # New York
        (40.4774, -74.2591),   # New Brunswick
        (40.2206, -74.7640),   # Trenton
        (39.9526, -75.1652),   # Philadelphia
    ],
    "RT-CHI-DET-01": [
        (41.8781, -87.6298),   # Chicago
        (41.6834, -86.2500),   # South Bend
        (42.2808, -83.7430),   # Ann Arbor
        (42.3314, -83.0458),   # Detroit
    ],
    "RT-LAX-SFO-01": [
        (34.0522, -118.2437),  # Los Angeles
        (35.3733, -119.0187),  # Bakersfield
        (36.7783, -119.4179),  # Fresno
        (37.3382, -121.8863),  # San Jose
        (37.7749, -122.4194),  # San Francisco
    ],
}

VEHICLE_TYPES = ["Truck", "Van", "Sedan", "SUV"]
DRIVER_IDS = [f"DRV-{str(i).zfill(3)}" for i in range(1, 51)]


class Vehicle:
    """Simulates a single vehicle moving along a route."""

    def __init__(self, vehicle_id: str):
        self.vehicle_id = vehicle_id
        self.route_id = random.choice(list(ROUTES.keys()))
        self.waypoints = ROUTES[self.route_id]
        self.current_waypoint_idx = 0
        self.progress = 0.0  # 0.0 to 1.0 between waypoints
        self.driver_id = random.choice(DRIVER_IDS)
        self.vehicle_type = random.choice(VEHICLE_TYPES)
        self.fuel_level = random.uniform(40.0, 100.0)
        self.odometer = random.randint(10000, 200000)
        self.base_speed = random.randint(60, 100)
        self.engine_temp = random.randint(80, 95)

    def get_position(self):
        """Interpolate position between current and next waypoint."""
        if self.current_waypoint_idx >= len(self.waypoints) - 1:
            self.current_waypoint_idx = 0
            self.progress = 0.0

        start = self.waypoints[self.current_waypoint_idx]
        end = self.waypoints[self.current_waypoint_idx + 1]

        lat = start[0] + (end[0] - start[0]) * self.progress
        lon = start[1] + (end[1] - start[1]) * self.progress
        return round(lat, 4), round(lon, 4)

    def advance(self):
        """Move the vehicle forward along the route."""
        self.progress += random.uniform(0.02, 0.08)
        if self.progress >= 1.0:
            self.current_waypoint_idx += 1
            self.progress = 0.0
            if self.current_waypoint_idx >= len(self.waypoints) - 1:
                self.current_waypoint_idx = 0

    def generate_event(self) -> dict:
        """Generate a telemetry event."""
        self.advance()
        lat, lon = self.get_position()

        # Simulate speed variations (occasional speeding ~10% of time)
        speed = self.base_speed + random.randint(-15, 25)
        if random.random() < 0.10:
            speed = random.randint(121, 160)  # Speeding event

        # Simulate engine temperature (occasional overheating ~5% of time)
        self.engine_temp += random.randint(-3, 3)
        if random.random() < 0.05:
            self.engine_temp = random.randint(105, 130)  # Overheat event
        else:
            self.engine_temp = max(75, min(100, self.engine_temp))

        # Fuel consumption
        self.fuel_level = max(5.0, self.fuel_level - random.uniform(0.01, 0.1))
        self.odometer += random.randint(1, 5)

        return {
            "vehicleId": self.vehicle_id,
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "latitude": lat,
            "longitude": lon,
            "speed_kmh": max(0, speed),
            "fuel_level_pct": round(self.fuel_level, 1),
            "engine_temp_c": self.engine_temp,
            "tire_pressure_psi": random.randint(28, 36),
            "odometer_km": self.odometer,
            "driver_id": self.driver_id,
            "route_id": self.route_id,
            "vehicle_type": self.vehicle_type,
            "event_type": "telemetry",
        }


def create_fleet(num_vehicles: int) -> list:
    """Create a fleet of simulated vehicles."""
    return [Vehicle(f"VH-{str(i).zfill(3)}") for i in range(1, num_vehicles + 1)]


def send_events(producer: EventHubProducerClient, fleet: list):
    """Send a batch of telemetry events to Event Hubs."""
    event_data_batch = producer.create_batch()
    events = []

    for vehicle in fleet:
        event = vehicle.generate_event()
        events.append(event)
        event_data_batch.add(EventData(json.dumps(event)))

    producer.send_batch(event_data_batch)
    return events


def main():
    parser = argparse.ArgumentParser(description="Vehicle Telemetry Simulator")
    parser.add_argument("--vehicles", type=int, default=10, help="Number of vehicles")
    parser.add_argument("--interval", type=int, default=5, help="Seconds between batches")
    parser.add_argument("--duration", type=int, default=0, help="Duration in seconds (0=infinite)")
    args = parser.parse_args()

    conn_str = os.environ.get("EVENT_HUB_CONNECTION_STRING")
    hub_name = os.environ.get("EVENT_HUB_NAME", "evh-vehicle-telemetry")

    if not conn_str:
        print("ERROR: Set EVENT_HUB_CONNECTION_STRING environment variable")
        sys.exit(1)

    fleet = create_fleet(args.vehicles)
    print(f"Fleet initialized: {args.vehicles} vehicles")
    print(f"Sending events every {args.interval} seconds...")
    print(f"Press Ctrl+C to stop\n")

    producer = EventHubProducerClient.from_connection_string(
        conn_str=conn_str,
        eventhub_name=hub_name,
    )

    start_time = time.time()
    batch_count = 0

    try:
        with producer:
            while True:
                events = send_events(producer, fleet)
                batch_count += 1

                timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
                for evt in events:
                    speed_marker = " ⚠️ SPEEDING" if evt["speed_kmh"] > 120 else ""
                    temp_marker = " 🔥 OVERHEAT" if evt["engine_temp_c"] > 100 else ""
                    print(
                        f"[{timestamp}] {evt['vehicleId']} | "
                        f"Speed: {evt['speed_kmh']:3d} km/h | "
                        f"Temp: {evt['engine_temp_c']}°C | "
                        f"Fuel: {evt['fuel_level_pct']:5.1f}% | "
                        f"({evt['latitude']}, {evt['longitude']})"
                        f"{speed_marker}{temp_marker}"
                    )

                print(f"--- Batch {batch_count}: {len(events)} events sent ---\n")

                if args.duration > 0 and (time.time() - start_time) >= args.duration:
                    print(f"Duration reached ({args.duration}s). Stopping.")
                    break

                time.sleep(args.interval)

    except KeyboardInterrupt:
        print(f"\nStopped. Sent {batch_count} batches ({batch_count * args.vehicles} events total).")


if __name__ == "__main__":
    main()
