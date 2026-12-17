package fr.trill.covoit.service;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.math.BigDecimal;

import static org.assertj.core.api.Assertions.assertThat;

class TripPricingServiceTest {

    private final TripPricingService pricingService = new TripPricingService();

    @Test
    @DisplayName("Répartit les frais entre le conducteur et les places proposées avec arrondi au centime")
    void estimate_WithStandardDistance_ComputesTotalAndSeatPrice() {
        TripPricingEstimate estimate = pricingService.estimate(new BigDecimal("50.00"), 3);

        assertThat(estimate.estimatedTotalCost()).isEqualByComparingTo("10.00");
        assertThat(estimate.pricePerSeat()).isEqualByComparingTo("2.50");
        assertThat(estimate.pricingRule()).isEqualTo(TripPricingService.PRICING_RULE);
    }

    @Test
    @DisplayName("Applique le plancher minimal de 0,50 € sur les trajets courts")
    void estimate_WithShortTrip_AppliesMinimumSeatPrice() {
        TripPricingEstimate estimate = pricingService.estimate(new BigDecimal("6.20"), 3);

        assertThat(estimate.estimatedTotalCost()).isEqualByComparingTo("1.24");
        assertThat(estimate.pricePerSeat()).isEqualByComparingTo("0.50");
    }

    @Test
    @DisplayName("Arrondit au centime supérieur à mi-chemin exact (HALF_UP)")
    void estimate_WithHalfwayCent_RoundsHalfUp() {
        TripPricingEstimate estimate = pricingService.estimate(new BigDecimal("12.15"), 1);

        // 12,15 * 0,20 = 2,43 € répartis sur 2 parts = 1,215 € -> 1,22 €
        assertThat(estimate.estimatedTotalCost()).isEqualByComparingTo("2.43");
        assertThat(estimate.pricePerSeat()).isEqualByComparingTo("1.22");
    }
}
