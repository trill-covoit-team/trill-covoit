package fr.trill.covoit.service;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;

class HaversineRoutingServiceTest {

    private final HaversineRoutingService routingService = new HaversineRoutingService();

    @Test
    @DisplayName("Estime une distance routière cohérente entre Tournefeuille et l'IUT Rangueil en mode secours")
    void calculateRoute_BetweenTournefeuilleAndIutRangueil_ReturnsFallbackEstimate() {
        RouteCalculation route = routingService.calculateRoute(43.5832, 1.3457, 43.5702, 1.4650);

        // Vol d'oiseau ~9,7 km -> estimé routier ~12,1 km
        assertThat(route.distanceKm().doubleValue()).isBetween(10.0, 15.0);
        assertThat(route.durationMinutes()).isPositive();
        assertThat(route.routeGeometry()).isNull();
        assertThat(route.routingSource()).isEqualTo(HaversineRoutingService.ROUTING_SOURCE);
    }

    @Test
    @DisplayName("Renvoie une distance quasi nulle pour deux points identiques")
    void haversineKm_WithSameCoordinates_ReturnsZero() {
        assertThat(HaversineRoutingService.haversineKm(43.5706, 1.4664, 43.5706, 1.4664))
                .isZero();
    }
}
