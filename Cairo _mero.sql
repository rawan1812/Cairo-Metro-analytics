-- =========================================================
-- Cairo Metro Database Schema (Simplified PK/FK structure)
-- =========================================================
CREATE DATABASE cairo_metro;
-- 1. STATIONS
CREATE TABLE stations (
    station_id INT PRIMARY KEY,
    station_name_ar VARCHAR(100) NOT NULL,
    station_name_en VARCHAR(100) NOT NULL,
    station_code VARCHAR(20) UNIQUE NOT NULL,
    district VARCHAR(50),
    latitude DECIMAL(9,6),
    longitude DECIMAL(9,6),
    station_type VARCHAR(30),
    opened_year INT CHECK (opened_year >= 1800),
    is_interchange BOOLEAN NOT NULL DEFAULT FALSE,
    status VARCHAR(30) NOT NULL DEFAULT 'Active'
);

SELECT * FROM stations;

-- 2. LINES
CREATE TABLE lines (
    line_id INT PRIMARY KEY,
    line_name VARCHAR(100) NOT NULL,
    line_code VARCHAR(10) UNIQUE NOT NULL,

    start_station_id INT NOT NULL,
    end_station_id INT NOT NULL,

    opening_year INT CHECK (opening_year >= 1800),
    status VARCHAR(30) NOT NULL DEFAULT 'Active',

    CONSTRAINT fk_line_start_station
        FOREIGN KEY (start_station_id)
        REFERENCES stations(station_id),

    CONSTRAINT fk_line_end_station
        FOREIGN KEY (end_station_id)
        REFERENCES stations(station_id),

    CONSTRAINT chk_line_start_end
        CHECK (start_station_id <> end_station_id)
);

SELECT * FROM lines;


-- 3. TRAINS
CREATE TABLE trains (
    train_id INT PRIMARY KEY,
    train_code VARCHAR(20) UNIQUE NOT NULL,
    train_model VARCHAR(100),
    primary_line_id INT,
    manufacture_year INT,
    capacity INT,
    status VARCHAR(50),

    CONSTRAINT fk_train_line
        FOREIGN KEY (primary_line_id)
        REFERENCES lines(line_id),

    CONSTRAINT chk_train_capacity
        CHECK (capacity IS NULL OR capacity > 0),

    CONSTRAINT chk_manufacture_year
        CHECK (
            manufacture_year IS NULL
            OR manufacture_year >= 1800
        )
);

SELECT * FROM trains;


-- 4. DRIVERS
CREATE TABLE drivers (
    driver_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    driver_code VARCHAR(20) UNIQUE NOT NULL,
    assigned_line_id INT NOT NULL,
    shift_type VARCHAR(20) NOT NULL,
    years_experience INT NOT NULL,
    employment_status VARCHAR(20) NOT NULL,

    CONSTRAINT fk_driver_line
        FOREIGN KEY (assigned_line_id)
        REFERENCES lines(line_id),

    CONSTRAINT chk_driver_experience
        CHECK (years_experience >= 0)
);

SELECT * FROM drivers;


-- 5. FARE CATEGORIES
CREATE TABLE fare_categories (
    fare_category_id INT PRIMARY KEY,
    category_name VARCHAR(50) NOT NULL,
    ticket_type VARCHAR(50) NOT NULL,
    base_fare_egp DECIMAL(10,2) NOT NULL,
    validity_period VARCHAR(30) NOT NULL,

    CONSTRAINT chk_base_fare
        CHECK (base_fare_egp >= 0)
);

SELECT * FROM fare_categories;


-- 6. TRIPS
CREATE TABLE trips (
    trip_id INT PRIMARY KEY,

    line_id INT NOT NULL,
    train_id INT NOT NULL,
    driver_id INT NOT NULL,

    trip_date DATE NOT NULL,
    departure_time TIME NOT NULL,

    origin_station_id INT NOT NULL,
    destination_station_id INT NOT NULL,

    scheduled_duration_min INT,
    delay_minutes INT DEFAULT 0,

    trip_status VARCHAR(30) NOT NULL,

    CONSTRAINT fk_trip_line
        FOREIGN KEY (line_id)
        REFERENCES lines(line_id),

    CONSTRAINT fk_trip_train
        FOREIGN KEY (train_id)
        REFERENCES trains(train_id),

    CONSTRAINT fk_trip_driver
        FOREIGN KEY (driver_id)
        REFERENCES drivers(driver_id),

    CONSTRAINT fk_trip_origin_station
        FOREIGN KEY (origin_station_id)
        REFERENCES stations(station_id),

    CONSTRAINT fk_trip_destination_station
        FOREIGN KEY (destination_station_id)
        REFERENCES stations(station_id),

    CONSTRAINT chk_trip_stations
        CHECK (origin_station_id <> destination_station_id),

    CONSTRAINT chk_duration
        CHECK (
            scheduled_duration_min IS NULL
            OR scheduled_duration_min > 0
        ),

    CONSTRAINT chk_delay
        CHECK (delay_minutes >= 0)
);

SELECT * FROM trips;


-- 7. PASSENGER TRANSACTIONS
CREATE TABLE passenger_transactions (
    transaction_id BIGINT PRIMARY KEY,

    trip_id INT NOT NULL,
    entry_station_id INT NOT NULL,
    exit_station_id INT NOT NULL,
    fare_category_id INT NOT NULL,

    transaction_datetime TIMESTAMP NOT NULL,

    payment_method VARCHAR(50) NOT NULL,
    fare_amount_egp NUMERIC(10,2) NOT NULL,

    CONSTRAINT fk_transaction_trip
        FOREIGN KEY (trip_id)
        REFERENCES trips(trip_id),

    CONSTRAINT fk_transaction_entry_station
        FOREIGN KEY (entry_station_id)
        REFERENCES stations(station_id),

    CONSTRAINT fk_transaction_exit_station
        FOREIGN KEY (exit_station_id)
        REFERENCES stations(station_id),

    CONSTRAINT fk_transaction_fare_category
        FOREIGN KEY (fare_category_id)
        REFERENCES fare_categories(fare_category_id),

    CONSTRAINT chk_transaction_stations
        CHECK (entry_station_id <> exit_station_id),

    CONSTRAINT chk_fare_amount
        CHECK (fare_amount_egp >= 0)
);

SELECT * FROM passenger_transactions;


-- 8. MAINTENANCE
CREATE TABLE maintenance (
    maintenance_id INT PRIMARY KEY,

    asset_type VARCHAR(20) NOT NULL,

    train_id INT,
    station_id INT,

    maintenance_type VARCHAR(50) NOT NULL,
    maintenance_date DATE NOT NULL,

    cost_egp DECIMAL(10,2) NOT NULL,
    downtime_hours DECIMAL(6,2) NOT NULL,

    CONSTRAINT fk_maintenance_train
        FOREIGN KEY (train_id)
        REFERENCES trains(train_id),

    CONSTRAINT fk_maintenance_station
        FOREIGN KEY (station_id)
        REFERENCES stations(station_id),

    CONSTRAINT chk_maintenance_asset
        CHECK (
            (asset_type = 'Train'
             AND train_id IS NOT NULL
             AND station_id IS NULL)

            OR

            (asset_type = 'Station'
             AND station_id IS NOT NULL
             AND train_id IS NULL)
        ),

    CONSTRAINT chk_maintenance_cost
        CHECK (cost_egp >= 0),

    CONSTRAINT chk_downtime
        CHECK (downtime_hours >= 0)
);

SELECT * FROM maintenance;


-- 9. INCIDENTS (simplified: line_id and train_id removed
--    since they are derivable through trip_id -> trips.line_id / trips.train_id)

CREATE TABLE incidents (
    incident_id INT PRIMARY KEY,
 
    trip_id INT NOT NULL,
    station_id INT NOT NULL,
 
    incident_type VARCHAR(20) NOT NULL,
    severity VARCHAR(10) NOT NULL,
 
    response_time_minutes INT NOT NULL,
    status VARCHAR(20) NOT NULL,
 
    CONSTRAINT fk_incident_trip
        FOREIGN KEY (trip_id)
        REFERENCES trips(trip_id),
 
    CONSTRAINT fk_incident_station
        FOREIGN KEY (station_id)
        REFERENCES stations(station_id),
 
    CONSTRAINT chk_response_time
        CHECK (response_time_minutes >= 0),
 
    CONSTRAINT chk_incident_type
        CHECK (incident_type IN (
            'Door Problem', 'Medical Emergency', 'Train Delay',
            'Escalator Fault', 'Power Failure', 'Signal Failure'
        )),
 
    CONSTRAINT chk_severity
        CHECK (severity IN ('Low', 'Medium', 'High', 'Critical'))
);

SELECT * FROM incidents;


-- Query 1: Top 3 Metro Lines by Trips, Passengers and Revenue

SELECT
    l.line_id,
    l.line_name,

    COUNT(DISTINCT t.trip_id) AS total_trips,

    COUNT(pt.transaction_id) AS total_passengers,

    COALESCE(SUM(pt.fare_amount_egp), 0)
        AS total_revenue_egp,

    ROUND(
        COALESCE(SUM(pt.fare_amount_egp), 0)
        / NULLIF(COUNT(DISTINCT t.trip_id), 0),
        2
    ) AS revenue_per_trip

FROM Lines l

LEFT JOIN trips t
    ON l.line_id = t.line_id

LEFT JOIN passenger_transactions pt
    ON t.trip_id = pt.trip_id

GROUP BY
    l.line_id,
    l.line_name

ORDER BY
    total_revenue_egp DESC

LIMIT 3;

-- Query 2: Top 5 Stations by Passenger Entry Volume

SELECT
    s.station_id,
    s.station_name_en,
    s.district,

    COUNT(pt.transaction_id) AS total_entries

FROM stations s

JOIN passenger_transactions pt
    ON s.station_id = pt.entry_station_id

GROUP BY
    s.station_id,
    s.station_name_en,
    s.district

ORDER BY
    total_entries DESC

LIMIT 5;

-- Query 3: Revenue Analysis by Fare Category

SELECT
    fc.category_name,
    fc.ticket_type,

    COUNT(pt.transaction_id) AS total_transactions,

    SUM(pt.fare_amount_egp) AS total_revenue_egp,

    AVG(pt.fare_amount_egp) AS average_fare_egp

FROM Fare_Categories fc

JOIN passenger_transactions pt
    ON fc.fare_category_id = pt.fare_category_id

GROUP BY
    fc.category_name,
    fc.ticket_type

ORDER BY
    total_revenue_egp DESC;

-- Query 4: Average Revenue per Trip by Metro Line

SELECT
    l.line_name,

    COUNT(DISTINCT t.trip_id) AS total_trips,

    COUNT(pt.transaction_id) AS total_passengers,

    SUM(pt.fare_amount_egp) AS total_revenue_egp,

    ROUND(
        SUM(pt.fare_amount_egp)
        / NULLIF(COUNT(DISTINCT t.trip_id), 0),
        2
    ) AS avg_revenue_per_trip

FROM Lines l

JOIN trips t
    ON l.line_id = t.line_id

JOIN passenger_transactions pt
    ON t.trip_id = pt.trip_id

GROUP BY
    l.line_name

ORDER BY
    avg_revenue_per_trip DESC;

-- Query 5: Top 5 Stations by Combined Entry and Exit Traffic

SELECT
    s.station_id,
    s.station_name_en,

    COUNT(DISTINCT pt.transaction_id)
        FILTER (
            WHERE pt.entry_station_id = s.station_id
        ) AS total_entries,

    COUNT(DISTINCT pt.transaction_id)
        FILTER (
            WHERE pt.exit_station_id = s.station_id
        ) AS total_exits,

    COUNT(DISTINCT pt.transaction_id) AS total_station_usage

FROM stations s

JOIN passenger_transactions pt
    ON s.station_id = pt.entry_station_id
    OR s.station_id = pt.exit_station_id

GROUP BY
    s.station_id,
    s.station_name_en

ORDER BY
    total_station_usage DESC

LIMIT 5;

-- Query 6: Passenger Traffic Comparison by Station Type

SELECT
    CASE
        WHEN s.is_interchange = TRUE
            THEN 'Interchange Station'
        ELSE 'Regular Station'
    END AS station_category,

    COUNT(s.station_id) AS total_stations,

    SUM(COALESCE(station_usage.total_entries, 0))
        AS total_passenger_entries,

    ROUND(
        AVG(COALESCE(station_usage.total_entries, 0)),
        2
    ) AS average_entries_per_station

FROM stations s

LEFT JOIN (
    SELECT
        entry_station_id,
        COUNT(*) AS total_entries
    FROM passenger_transactions
    GROUP BY entry_station_id
) station_usage
    ON s.station_id = station_usage.entry_station_id

GROUP BY
    CASE
        WHEN s.is_interchange = TRUE
            THEN 'Interchange Station'
        ELSE 'Regular Station'
    END

ORDER BY
    total_passenger_entries DESC;

-- Query 7: Passenger Demand by District

SELECT
    s.district,

    COUNT(DISTINCT s.station_id) AS total_stations,

    COUNT(pt.transaction_id) AS total_passengers,

    AVG(pt.fare_amount_egp) AS average_fare_egp

FROM stations s

JOIN passenger_transactions pt
    ON s.station_id = pt.entry_station_id

GROUP BY
    s.district

ORDER BY
    total_passengers DESC;

-- Query 8: Top 5 Most Operated Trains and Average Delay

SELECT
    tr.train_id,
    tr.train_code,
    tr.train_model,

    COUNT(t.trip_id) AS total_trips,

    AVG(t.delay_minutes) AS average_delay_minutes,

    SUM(t.delay_minutes) AS total_delay_minutes

FROM trains tr

JOIN trips t
    ON tr.train_id = t.train_id

GROUP BY
    tr.train_id,
    tr.train_code,
    tr.train_model

ORDER BY
    total_trips DESC

LIMIT 5;

-- Query 9: Metro Lines Ranked by Average Delay

SELECT
    l.line_name,

    COUNT(t.trip_id) AS total_trips,

    AVG(t.delay_minutes) AS average_delay_minutes,

    MAX(t.delay_minutes) AS maximum_delay_minutes,

    SUM(
        CASE
            WHEN t.delay_minutes > 0
                THEN 1
            ELSE 0
        END
    ) AS delayed_trips

FROM Lines l

JOIN trips t
    ON l.line_id = t.line_id

GROUP BY
    l.line_name

ORDER BY
    average_delay_minutes DESC;

-- Query 10: Train Age and Operational Performance Analysis

SELECT
    CASE
        WHEN EXTRACT(YEAR FROM CURRENT_DATE)
             - tr.manufacture_year <= 10
            THEN 'New Trains'

        WHEN EXTRACT(YEAR FROM CURRENT_DATE)
             - tr.manufacture_year <= 20
            THEN 'Mid-Age Trains'

        ELSE 'Old Trains'
    END AS train_age_category,

    COUNT(DISTINCT tr.train_id) AS total_trains,

    COUNT(t.trip_id) AS total_trips,

    AVG(t.delay_minutes) AS average_delay_minutes,

    AVG(tr.capacity) AS average_capacity

FROM trains tr

LEFT JOIN trips t
    ON tr.train_id = t.train_id

GROUP BY
    CASE
        WHEN EXTRACT(YEAR FROM CURRENT_DATE)
             - tr.manufacture_year <= 10
            THEN 'New Trains'

        WHEN EXTRACT(YEAR FROM CURRENT_DATE)
             - tr.manufacture_year <= 20
            THEN 'Mid-Age Trains'

        ELSE 'Old Trains'
    END

ORDER BY
    average_delay_minutes DESC;

-- Query 11: Top 5 Trains by Maintenance Cost

SELECT
    tr.train_id,
    tr.train_code,
    tr.train_model,

    COUNT(m.maintenance_id) AS maintenance_count,

    SUM(m.cost_egp) AS total_maintenance_cost_egp,

    AVG(m.downtime_hours) AS average_downtime_hours,

    SUM(m.downtime_hours) AS total_downtime_hours

FROM trains tr

JOIN Maintenance m
    ON tr.train_id = m.train_id

WHERE
    m.asset_type = 'Train'

GROUP BY
    tr.train_id,
    tr.train_code,
    tr.train_model

ORDER BY
    total_maintenance_cost_egp DESC

LIMIT 5;

-- Query 12: Maintenance Cost Distribution by Asset Type

SELECT
    asset_type,

    COUNT(maintenance_id) AS total_maintenance_records,

    SUM(cost_egp) AS total_maintenance_cost_egp,

    AVG(cost_egp) AS average_maintenance_cost_egp,

    SUM(downtime_hours) AS total_downtime_hours

FROM Maintenance

GROUP BY
    asset_type

ORDER BY
    total_maintenance_cost_egp DESC;

-- Query 13: Incident Frequency and Response Time by Metro Line

SELECT
    l.line_name,

    COUNT(i.incident_id) AS total_incidents,

    ROUND(
        AVG(i.response_time_minutes), 2
    ) AS average_response_time_minutes,

    MAX(i.response_time_minutes)
        AS maximum_response_time_minutes,

    COUNT(
        CASE
            WHEN i.severity = 'High'
                THEN 1
        END
    ) AS high_severity_incidents

FROM lines l

JOIN trips t
    ON l.line_id = t.line_id

JOIN incidents i
    ON t.trip_id = i.trip_id

GROUP BY
    l.line_name

ORDER BY
    total_incidents DESC;

-- Query 14: Trips with Delay Above Overall Average

SELECT
    t.trip_id,
    l.line_name,
    tr.train_code,
    t.trip_date,
    t.delay_minutes,
    t.trip_status

FROM trips t

JOIN Lines l
    ON t.line_id = l.line_id

JOIN trains tr
    ON t.train_id = tr.train_id

WHERE
    t.delay_minutes > (
        SELECT AVG(delay_minutes)
        FROM trips
        WHERE delay_minutes IS NOT NULL
    )

ORDER BY
    t.delay_minutes DESC;

-- Q15: Fare Categories with Revenue Above Average
-- Business Question:
-- Which fare categories generate revenue above
-- the average revenue across all fare categories?

SELECT
    fc.category_name,
    fc.ticket_type,

    COUNT(pt.transaction_id) AS total_transactions,

    SUM(pt.fare_amount_egp) AS total_revenue_egp,

    AVG(pt.fare_amount_egp) AS average_fare_egp

FROM Fare_Categories fc

JOIN passenger_transactions pt
    ON fc.fare_category_id = pt.fare_category_id

GROUP BY
    fc.category_name,
    fc.ticket_type

HAVING
    SUM(pt.fare_amount_egp) > (
        SELECT AVG(category_revenue)
        FROM (
            SELECT
                SUM(fare_amount_egp) AS category_revenue

            FROM passenger_transactions

            GROUP BY fare_category_id

        ) AS revenue_summary
    )

ORDER BY
    total_revenue_egp DESC;
	