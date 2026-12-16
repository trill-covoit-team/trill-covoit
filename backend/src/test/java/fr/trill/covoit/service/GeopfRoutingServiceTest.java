package fr.trill.covoit.service;

import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.EnumSource;
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.net.InetSocketAddress;
import java.time.Duration;
import java.util.stream.Stream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.startsWith;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.*;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withStatus;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

class GeopfRoutingServiceTest {

    private static final String BASE_URL = "https://data.geopf.fr";
    private static final double DEPARTURE_LAT = 43.5832;
    private static final double DEPARTURE_LNG = 1.3457;
    private static final double ARRIVAL_LAT = 43.5702;
    private static final double ARRIVAL_LNG = 1.4650;

    private final HaversineRoutingService fallback = new HaversineRoutingService();
    private final ObjectMapper objectMapper = new ObjectMapper();

    private MockRestServiceServer mockServer;
    private GeopfRoutingService routingService;

    private static Stream<Arguments> invalidPayloads() {
        return Stream.of(
                Arguments.of("réponse vide", ""),
                Arguments.of("JSON malformé", "{not-json"),
                Arguments.of("distance absente", """
                        {"duration": 15.0, "geometry": {"coordinates": [[1.3457, 43.5832], [1.4650, 43.5702]]}}
                        """),
                Arguments.of("distance nulle", """
                        {"distance": 0, "duration": 15.0, "geometry": {"coordinates": [[1.3457, 43.5832], [1.4650, 43.5702]]}}
                        """),
                Arguments.of("durée négative", """
                        {"distance": 12.5, "duration": -2.0, "geometry": {"coordinates": [[1.3457, 43.5832], [1.4650, 43.5702]]}}
                        """),
                Arguments.of("géométrie absente", """
                        {"distance": 12.5, "duration": 15.0}
                        """),
                Arguments.of("moins de 2 points", """
                        {"distance": 12.5, "duration": 15.0, "geometry": {"coordinates": [[1.3457, 43.5832]]}}
                        """),
                Arguments.of("coordonnée malformée", """
                        {"distance": 12.5, "duration": 15.0, "geometry": {"coordinates": [[1.3457], [1.4650, 43.5702]]}}
                        """)
        );
    }

    @BeforeEach
    void setUp() {
        RestClient.Builder builder = RestClient.builder().baseUrl(BASE_URL);
        mockServer = MockRestServiceServer.bindTo(builder).build();
        routingService = new GeopfRoutingService(fallback, objectMapper, builder.build());
    }

    @Test
    @DisplayName("Appelle la Géoplateforme avec lng,lat et convertit la réponse GeoJSON au format attendu")
    void calculateRoute_WithValidGeopfResponse_ReturnsRouteWithConvertedPoints() {
        String geopfResponse = """
                {
                  "distance": 15.886,
                  "duration": 28.4,
                  "geometry": {
                    "type": "LineString",
                    "coordinates": [
                      [1.345629, 43.583189],
                      [1.402100, 43.578400],
                      [1.464998, 43.569623]
                    ]
                  }
                }
                """;

        mockServer.expect(method(HttpMethod.GET))
                .andExpect(requestTo(startsWith(BASE_URL + "/navigation/itineraire?")))
                .andExpect(queryParam("resource", "bdtopo-osrm"))
                .andExpect(queryParam("start", "1.345700,43.583200"))
                .andExpect(queryParam("end", "1.465000,43.570200"))
                .andExpect(queryParam("distanceUnit", "kilometer"))
                .andExpect(queryParam("timeUnit", "minute"))
                .andExpect(queryParam("getSteps", "false"))
                .andExpect(queryParam("getBbox", "false"))
                .andRespond(withSuccess(geopfResponse, MediaType.APPLICATION_JSON));

        RouteCalculation route = routingService.calculateRoute(
                DEPARTURE_LAT, DEPARTURE_LNG, ARRIVAL_LAT, ARRIVAL_LNG);

        mockServer.verify();
        assertThat(route.distanceKm()).isEqualByComparingTo("15.89");
        assertThat(route.durationMinutes()).isEqualTo(28);
        assertThat(route.routingSource()).isEqualTo(GeopfRoutingService.ROUTING_SOURCE);

        JsonNode points = objectMapper.readTree(route.routeGeometry());
        assertThat(points.isArray()).isTrue();
        assertThat(points).hasSize(3);
        assertThat(points.get(0).get("lat").asDouble()).isEqualTo(43.583189);
        assertThat(points.get(0).get("lng").asDouble()).isEqualTo(1.345629);
        assertThat(points.get(2).get("lat").asDouble()).isEqualTo(43.569623);
        assertThat(points.get(2).get("lng").asDouble()).isEqualTo(1.464998);
    }

    @Test
    @DisplayName("Applique les bornes minimales de distance (0,10 km) et de durée (1 min)")
    void calculateRoute_WithVeryShortRoute_AppliesMinimumBounds() {
        String geopfResponse = """
                {
                  "distance": 0.04,
                  "duration": 0.2,
                  "geometry": {
                    "type": "LineString",
                    "coordinates": [
                      [1.3457, 43.5832],
                      [1.3461, 43.5834]
                    ]
                  }
                }
                """;

        mockServer.expect(method(HttpMethod.GET))
                .andRespond(withSuccess(geopfResponse, MediaType.APPLICATION_JSON));

        RouteCalculation route = routingService.calculateRoute(43.5832, 1.3457, 43.5834, 1.3461);

        mockServer.verify();
        assertThat(route.distanceKm()).isEqualByComparingTo("0.10");
        assertThat(route.durationMinutes()).isEqualTo(1);
        assertThat(route.routingSource()).isEqualTo(GeopfRoutingService.ROUTING_SOURCE);
    }

    @ParameterizedTest(name = "HTTP {0}")
    @EnumSource(value = HttpStatus.class, names = {"BAD_REQUEST", "SERVICE_UNAVAILABLE"})
    @DisplayName("Bascule sur Haversine quand la Géoplateforme renvoie une erreur HTTP")
    void calculateRoute_WithHttpError_FallsBackToHaversine(HttpStatus status) {
        mockServer.expect(method(HttpMethod.GET))
                .andRespond(withStatus(status));

        RouteCalculation route = routingService.calculateRoute(
                DEPARTURE_LAT, DEPARTURE_LNG, ARRIVAL_LAT, ARRIVAL_LNG);

        mockServer.verify();
        assertThat(route).isEqualTo(fallback.calculateRoute(
                DEPARTURE_LAT, DEPARTURE_LNG, ARRIVAL_LAT, ARRIVAL_LNG));
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("invalidPayloads")
    @DisplayName("Bascule sur Haversine quand la réponse JSON est vide, invalide ou incomplète")
    void calculateRoute_WithInvalidPayload_FallsBackToHaversine(String caseLabel, String body) {
        mockServer.expect(method(HttpMethod.GET))
                .andRespond(withSuccess(body, MediaType.APPLICATION_JSON));

        RouteCalculation route = routingService.calculateRoute(
                DEPARTURE_LAT, DEPARTURE_LNG, ARRIVAL_LAT, ARRIVAL_LNG);

        mockServer.verify();
        assertThat(route).isEqualTo(fallback.calculateRoute(
                DEPARTURE_LAT, DEPARTURE_LNG, ARRIVAL_LAT, ARRIVAL_LNG));
    }

    @Test
    @DisplayName("Bascule sur Haversine lorsque la Géoplateforme dépasse le délai imparti")
    void calculateRoute_WhenGeopfTimesOut_FallsBackToHaversine() throws Exception {
        HttpServer slowServer = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        slowServer.createContext("/navigation/itineraire", exchange -> {
            try {
                Thread.sleep(500);
            } catch (InterruptedException interrupted) {
                Thread.currentThread().interrupt();
            }
            exchange.close();
        });
        slowServer.start();

        try {
            String slowBaseUrl = "http://127.0.0.1:" + slowServer.getAddress().getPort();
            GeopfRoutingService timeoutService = new GeopfRoutingService(
                    fallback, objectMapper, slowBaseUrl, Duration.ofMillis(150));

            RouteCalculation route = timeoutService.calculateRoute(
                    DEPARTURE_LAT, DEPARTURE_LNG, ARRIVAL_LAT, ARRIVAL_LNG);

            assertThat(route).isEqualTo(fallback.calculateRoute(
                    DEPARTURE_LAT, DEPARTURE_LNG, ARRIVAL_LAT, ARRIVAL_LNG));
        } finally {
            slowServer.stop(0);
        }
    }
}
