CREATE INDEX trips_finished_by_start ON bike.trips (started_at)
    INCLUDE (trip_id, start_station_id, end_station_id, fare)
    WHERE ended_at IS NOT NULL;
