package fr.trill.covoit.model;

import fr.trill.covoit.model.enums.TripStatus;
import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.time.Instant;

@Entity
@Table(name = "trip")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Trip {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "trip_id")
    private Long tripId;

    @Column(name = "departure_address", nullable = false, columnDefinition = "TEXT")
    private String departureAddress;

    @Column(name = "departure_lat", nullable = false)
    private Double departureLat;

    @Column(name = "departure_lng", nullable = false)
    private Double departureLng;

    @Column(name = "arrival_address", nullable = false, columnDefinition = "TEXT")
    private String arrivalAddress;

    @Column(name = "arrival_lat", nullable = false)
    private Double arrivalLat;

    @Column(name = "arrival_lng", nullable = false)
    private Double arrivalLng;

    @Column(name = "departure_datetime", nullable = false)
    private Instant departureDatetime;

    @Column(name = "offered_seats", nullable = false)
    private Integer offeredSeats;

    @Column(name = "available_seats", nullable = false)
    private Integer availableSeats;

    @Column(name = "distance_km", nullable = false, precision = 8, scale = 2)
    private BigDecimal distanceKm;

    @Column(name = "duration_minutes", nullable = false)
    private Integer durationMinutes;

    @Column(name = "route_geometry", columnDefinition = "TEXT")
    private String routeGeometry;

    @Column(name = "estimated_total_cost", nullable = false, precision = 10, scale = 2)
    private BigDecimal estimatedTotalCost;

    @Column(name = "price_per_seat", nullable = false, precision = 10, scale = 2)
    private BigDecimal pricePerSeat;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 20)
    private TripStatus status;

    @Version
    @Column(name = "version", nullable = false)
    private Long version;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "driver_id", nullable = false)
    private AppUser driver;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "vehicle_id", nullable = false)
    private Vehicle vehicle;
}
