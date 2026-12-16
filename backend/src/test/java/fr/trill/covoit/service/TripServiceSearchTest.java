package fr.trill.covoit.service;

import fr.trill.covoit.dto.SearchTripsRequest;
import fr.trill.covoit.dto.TripResponse;
import fr.trill.covoit.repository.AppUserRepository;
import fr.trill.covoit.repository.TripRepository;
import fr.trill.covoit.repository.VehicleRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneOffset;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.verifyNoInteractions;

@ExtendWith(MockitoExtension.class)
class TripServiceSearchTest {

    @Mock
    private AppUserRepository appUserRepository;
    @Mock
    private VehicleRepository vehicleRepository;
    @Mock
    private TripRepository tripRepository;
    @Mock
    private AppUserService appUserService;
    @Mock
    private RoutingService routingService;
    @Mock
    private TripPricingService tripPricingService;

    private TripService tripService;

    @BeforeEach
    void setUp() {
        Clock fixedClock = Clock.fixed(Instant.parse("2027-01-15T10:00:00Z"), ZoneOffset.UTC);
        tripService = new TripService(
                appUserRepository,
                vehicleRepository,
                tripRepository,
                appUserService,
                routingService,
                tripPricingService,
                fixedClock
        );
    }

    @Test
    @DisplayName("Applique un rayon par défaut de 2 km pour un trajet court (< 15 km)")
    void resolveSearchRadiusKm_WithShortTripAndNoRadius_Returns2Km() {
        SearchTripsRequest request = baseRequest();
        // Tournefeuille -> IUT Rangueil (~9,7 km à vol d'oiseau)
        request.setDepartureLat(43.5832);
        request.setDepartureLng(1.3457);
        request.setArrivalLat(43.5702);
        request.setArrivalLng(1.4650);

        assertThat(tripService.resolveSearchRadiusKm(request)).isEqualTo(2.0);
    }

    @Test
    @DisplayName("Applique un rayon par défaut de 5 km pour un trajet long (>= 15 km)")
    void resolveSearchRadiusKm_WithLongTripAndNoRadius_Returns5Km() {
        SearchTripsRequest request = baseRequest();
        // Toulouse -> Montauban (~46,5 km à vol d'oiseau)
        request.setDepartureLat(43.6047);
        request.setDepartureLng(1.4442);
        request.setArrivalLat(44.0176);
        request.setArrivalLng(1.3549);

        assertThat(tripService.resolveSearchRadiusKm(request)).isEqualTo(5.0);
    }

    @Test
    @DisplayName("Respecte le rayon explicitement fourni par l'utilisateur")
    void resolveSearchRadiusKm_WithExplicitRadius_UsesRequestedRadius() {
        SearchTripsRequest request = baseRequest();
        request.setRadiusKm(12.5);

        assertThat(tripService.resolveSearchRadiusKm(request)).isEqualTo(12.5);
    }

    @Test
    @DisplayName("Convertit une journée complète Europe/Paris (hiver et été) en bornes UTC et ignore timeMarginMinutes sans heure")
    void resolveSearchTimeWindow_WithoutDepartureTime_CoversFullParisDayInUtc() {
        SearchTripsRequest winterRequest = baseRequest();
        winterRequest.setDate(LocalDate.of(2027, 1, 15));
        winterRequest.setTimeMarginMinutes(15);

        TripService.SearchTimeWindow winterWindow = tripService.resolveSearchTimeWindow(winterRequest);
        assertThat(winterWindow.start()).isEqualTo(Instant.parse("2027-01-14T23:00:00Z"));
        assertThat(winterWindow.end()).isEqualTo(Instant.parse("2027-01-15T23:00:00Z"));
        assertThat(winterWindow.inclusiveEnd()).isFalse();

        SearchTripsRequest summerRequest = baseRequest();
        summerRequest.setDate(LocalDate.of(2027, 7, 15));

        TripService.SearchTimeWindow summerWindow = tripService.resolveSearchTimeWindow(summerRequest);
        assertThat(summerWindow.start()).isEqualTo(Instant.parse("2027-07-14T22:00:00Z"));
        assertThat(summerWindow.end()).isEqualTo(Instant.parse("2027-07-15T22:00:00Z"));
        assertThat(summerWindow.inclusiveEnd()).isFalse();
    }

    @Test
    @DisplayName("Applique une marge par défaut de ±60 minutes autour de l'heure souhaitée")
    void resolveSearchTimeWindow_WithDepartureTimeAndDefaultMargin_UsesPlusMinus60Minutes() {
        SearchTripsRequest request = baseRequest();
        request.setDate(LocalDate.of(2027, 1, 15));
        request.setDepartureTime(LocalTime.of(8, 0));

        TripService.SearchTimeWindow window = tripService.resolveSearchTimeWindow(request);
        // 08:00 CET = 07:00 UTC -> [06:00 UTC, 08:00 UTC]
        assertThat(window.start()).isEqualTo(Instant.parse("2027-01-15T06:00:00Z"));
        assertThat(window.end()).isEqualTo(Instant.parse("2027-01-15T08:00:00Z"));
        assertThat(window.inclusiveEnd()).isTrue();
    }

    @Test
    @DisplayName("Autorise une marge horaire qui déborde avant minuit")
    void resolveSearchTimeWindow_WithCustomMarginCrossingMidnight_CrossesDayBoundary() {
        SearchTripsRequest request = baseRequest();
        request.setDate(LocalDate.of(2027, 1, 15));
        request.setDepartureTime(LocalTime.of(0, 30));
        request.setTimeMarginMinutes(60);

        TripService.SearchTimeWindow window = tripService.resolveSearchTimeWindow(request);
        // 00:30 CET ± 60 min -> 23:30 la veille (22:30Z) à 01:30 (00:30Z)
        assertThat(window.start()).isEqualTo(Instant.parse("2027-01-14T22:30:00Z"));
        assertThat(window.end()).isEqualTo(Instant.parse("2027-01-15T00:30:00Z"));
        assertThat(window.inclusiveEnd()).isTrue();
    }

    @Test
    @DisplayName("Renvoie une liste vide sans interroger la base quand toute la fenêtre recherchée est passée")
    void searchTrips_WhenWindowIsInThePast_ReturnsEmptyWithoutQueryingRepository() {
        SearchTripsRequest request = baseRequest();
        request.setDate(LocalDate.of(2027, 1, 14));

        List<TripResponse> result = tripService.searchTrips(request);

        assertThat(result).isEmpty();
        verifyNoInteractions(tripRepository);
    }

    private SearchTripsRequest baseRequest() {
        SearchTripsRequest request = new SearchTripsRequest();
        request.setDepartureLat(43.5832);
        request.setDepartureLng(1.3457);
        request.setArrivalLat(43.5702);
        request.setArrivalLng(1.4650);
        request.setDate(LocalDate.of(2027, 1, 15));
        return request;
    }
}
