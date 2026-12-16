package fr.trill.covoit.repository;

import fr.trill.covoit.model.Trip;
import fr.trill.covoit.model.Vehicle;
import fr.trill.covoit.model.enums.TripStatus;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;

@Repository
public interface TripRepository extends JpaRepository<Trip, Long> {

    boolean existsByVehicleAndStatusAndOfferedSeatsGreaterThan(
            Vehicle vehicle, TripStatus status, Integer capacity);

    boolean existsByVehicleAndStatus(Vehicle vehicle, TripStatus status);

    @EntityGraph(attributePaths = {"driver", "vehicle"})
    List<Trip> findByDriver_UserIdOrderByDepartureDatetimeDesc(Long userId);

    // Proximité calculée par Haversine en SQL (PI / 180 ≈ 0.017453292519943295)
    // avec JOIN FETCH pour éviter les requêtes N+1 sur le conducteur et le véhicule.
    @Query("""
            SELECT t FROM Trip t
            JOIN FETCH t.driver
            JOIN FETCH t.vehicle
            WHERE t.status = :status
              AND t.departureDatetime > :now
              AND t.departureDatetime >= :windowStart
              AND (
                    (:inclusiveWindowEnd = true AND t.departureDatetime <= :windowEnd)
                    OR (:inclusiveWindowEnd = false AND t.departureDatetime < :windowEnd)
                  )
              AND t.availableSeats >= :minSeats
              AND (:maxPrice IS NULL OR t.pricePerSeat <= :maxPrice)
              AND (2.0 * 6371.0 * asin(sqrt(least(1.0,
                    power(sin(((t.departureLat - :departureLat) * 0.017453292519943295) / 2.0), 2)
                    + cos(:departureLat * 0.017453292519943295)
                      * cos(t.departureLat * 0.017453292519943295)
                      * power(sin(((t.departureLng - :departureLng) * 0.017453292519943295) / 2.0), 2)
              )))) <= :radiusKm
              AND (2.0 * 6371.0 * asin(sqrt(least(1.0,
                    power(sin(((t.arrivalLat - :arrivalLat) * 0.017453292519943295) / 2.0), 2)
                    + cos(:arrivalLat * 0.017453292519943295)
                      * cos(t.arrivalLat * 0.017453292519943295)
                      * power(sin(((t.arrivalLng - :arrivalLng) * 0.017453292519943295) / 2.0), 2)
              )))) <= :radiusKm
            ORDER BY t.departureDatetime ASC
            """)
    List<Trip> searchAvailableTrips(
            @Param("status") TripStatus status,
            @Param("now") Instant now,
            @Param("windowStart") Instant windowStart,
            @Param("windowEnd") Instant windowEnd,
            @Param("inclusiveWindowEnd") boolean inclusiveWindowEnd,
            @Param("minSeats") int minSeats,
            @Param("maxPrice") BigDecimal maxPrice,
            @Param("departureLat") double departureLat,
            @Param("departureLng") double departureLng,
            @Param("arrivalLat") double arrivalLat,
            @Param("arrivalLng") double arrivalLng,
            @Param("radiusKm") double radiusKm
    );
}
