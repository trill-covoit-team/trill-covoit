package fr.trill.covoit.dto;

import com.fasterxml.jackson.annotation.JsonPropertyOrder;
import lombok.Builder;
import lombok.Getter;

import java.math.BigDecimal;

@Getter
@Builder
@JsonPropertyOrder({
        "distanceKm", "durationMinutes", "estimatedTotalCost",
        "pricePerSeat", "pricingRule"
})
public class EstimateTripResponse {

    private BigDecimal distanceKm;
    private Integer durationMinutes;
    private BigDecimal estimatedTotalCost;
    private BigDecimal pricePerSeat;
    private String pricingRule;
}
