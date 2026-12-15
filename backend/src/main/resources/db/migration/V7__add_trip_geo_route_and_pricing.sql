ALTER TABLE trip
    ADD COLUMN departure_lat        DOUBLE PRECISION,
    ADD COLUMN departure_lng        DOUBLE PRECISION,
    ADD COLUMN arrival_lat          DOUBLE PRECISION,
    ADD COLUMN arrival_lng          DOUBLE PRECISION,
    ADD COLUMN distance_km          NUMERIC(8, 2),
    ADD COLUMN duration_minutes     INT,
    ADD COLUMN route_geometry       TEXT,
    ADD COLUMN estimated_total_cost NUMERIC(10, 2),
    ADD COLUMN price_per_seat       NUMERIC(10, 2),
    ADD COLUMN available_seats      INT,
    ADD COLUMN version              BIGINT NOT NULL DEFAULT 0;

UPDATE trip
SET departure_lat        = 0,
    departure_lng        = 0,
    arrival_lat          = 0,
    arrival_lng          = 0,
    distance_km          = 1.00,
    duration_minutes     = 1,
    estimated_total_cost = 0.20,
    price_per_seat       = 0.50,
    available_seats      = offered_seats
WHERE available_seats IS NULL;

ALTER TABLE trip
    ALTER COLUMN departure_lat SET NOT NULL,
    ALTER COLUMN departure_lng SET NOT NULL,
    ALTER COLUMN arrival_lat SET NOT NULL,
    ALTER COLUMN arrival_lng SET NOT NULL,
    ALTER COLUMN distance_km SET NOT NULL,
    ALTER COLUMN duration_minutes SET NOT NULL,
    ALTER COLUMN estimated_total_cost SET NOT NULL,
    ALTER COLUMN price_per_seat SET NOT NULL,
    ALTER COLUMN available_seats SET NOT NULL,
    ADD CONSTRAINT chk_trip_departure_lat CHECK (departure_lat BETWEEN -90 AND 90),
    ADD CONSTRAINT chk_trip_departure_lng CHECK (departure_lng BETWEEN -180 AND 180),
    ADD CONSTRAINT chk_trip_arrival_lat CHECK (arrival_lat BETWEEN -90 AND 90),
    ADD CONSTRAINT chk_trip_arrival_lng CHECK (arrival_lng BETWEEN -180 AND 180),
    ADD CONSTRAINT chk_trip_distance_km CHECK (distance_km > 0),
    ADD CONSTRAINT chk_trip_duration_minutes CHECK (duration_minutes > 0),
    ADD CONSTRAINT chk_trip_estimated_total_cost CHECK (estimated_total_cost >= 0),
    ADD CONSTRAINT chk_trip_price_per_seat CHECK (price_per_seat >= 0),
    ADD CONSTRAINT chk_trip_available_seats CHECK (available_seats >= 0 AND available_seats <= offered_seats);

CREATE INDEX idx_trip_status_departure
    ON trip (status, departure_datetime);
