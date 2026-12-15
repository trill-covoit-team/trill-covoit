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
    @DisplayName("Arrondit au centime supérieur à mi-chemin (HALF_UP)")
    void estimate_WithFractionalDivision_RoundsHalfUp() {
        TripPricingEstimate estimate = pricingService.estimate(new BigDecimal("25.00"), 2);

        // 25 * 0,20 = 5,00 € répartis sur 3 parts = 1,666... -> 1,67 €
        assertThat(estimate.estimatedTotalCost()).isEqualByComparingTo("5.00");
        assertThat(estimate.pricePerSeat()).isEqualByComparingTo("1.67");
    }
}
