package fr.trill.covoit.dto;

import com.fasterxml.jackson.annotation.JsonPropertyOrder;
import fr.trill.covoit.model.enums.TripStatus;
import lombok.Builder;
import lombok.Getter;

import java.math.BigDecimal;
import java.time.Instant;

@Getter
@Builder
@JsonPropertyOrder({
        "tripId", "departureAddress", "departureLat", "departureLng",
        "arrivalAddress", "arrivalLat", "arrivalLng", "departureDatetime",
        "offeredSeats", "availableSeats", "distanceKm", "durationMinutes",
        "estimatedTotalCost", "pricePerSeat", "pricingRule",
        "status", "driver", "vehicle"
})
public class TripResponse {

    private Long tripId;
    private String departureAddress;
    private Double departureLat;
    private Double departureLng;
    private String arrivalAddress;
    private Double arrivalLat;
    private Double arrivalLng;
    private Instant departureDatetime;
    private Integer offeredSeats;
    private Integer availableSeats;
    private BigDecimal distanceKm;
    private Integer durationMinutes;
    private BigDecimal estimatedTotalCost;
    private BigDecimal pricePerSeat;
    private String pricingRule;
    private TripStatus status;
    private PublicUserResponse driver;
    private VehicleResponse vehicle;
}
