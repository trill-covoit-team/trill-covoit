package fr.trill.covoit.service;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Primary;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

@Slf4j
@Service
@Primary
@ConditionalOnProperty(name = "app.routing.geopf.enabled", havingValue = "true", matchIfMissing = true)
public class GeopfRoutingService implements RoutingService {

    public static final String ROUTING_SOURCE = "GEOPF_OSRM";

    private final HaversineRoutingService fallback;
    private final ObjectMapper objectMapper;
    private final RestClient restClient;

    @Autowired
    public GeopfRoutingService(
            HaversineRoutingService fallback,
            ObjectMapper objectMapper,
            @Value("${app.routing.geopf.base-url:https://data.geopf.fr}") String baseUrl,
            @Value("${app.routing.geopf.timeout:3s}") Duration timeout) {
        this(fallback, objectMapper, createRestClient(baseUrl, timeout));
    }

    GeopfRoutingService(HaversineRoutingService fallback, ObjectMapper objectMapper, RestClient restClient) {
        this.fallback = fallback;
        this.objectMapper = objectMapper;
        this.restClient = restClient;
    }

    private static RestClient createRestClient(String baseUrl, Duration timeout) {
        SimpleClientHttpRequestFactory requestFactory = new SimpleClientHttpRequestFactory();
        requestFactory.setConnectTimeout(timeout);
        requestFactory.setReadTimeout(timeout);
        return RestClient.builder()
                .baseUrl(baseUrl)
                .requestFactory(requestFactory)
                .build();
    }

    private static String formatCoordinate(double lng, double lat) {
        return String.format(Locale.ROOT, "%.6f,%.6f", lng, lat);
    }

    @Override
    public RouteCalculation calculateRoute(double departureLat, double departureLng, double arrivalLat, double arrivalLng) {
        try {
            String start = formatCoordinate(departureLng, departureLat);
            String end = formatCoordinate(arrivalLng, arrivalLat);

            String responseBody = restClient.get()
                    .uri(uriBuilder -> uriBuilder
                            .path("/navigation/itineraire")
                            .queryParam("resource", "bdtopo-osrm")
                            .queryParam("start", start)
                            .queryParam("end", end)
                            .queryParam("distanceUnit", "kilometer")
                            .queryParam("timeUnit", "minute")
                            .queryParam("getSteps", false)
                            .queryParam("getBbox", false)
                            .build())
                    .retrieve()
                    .body(String.class);

            return parseResponse(responseBody);
        } catch (RuntimeException exception) {
            log.warn("Échec du calcul d'itinéraire Géoplateforme ({},{} -> {},{}), bascule en mode dégradé : {}",
                    departureLat, departureLng, arrivalLat, arrivalLng, exception.getMessage());
            return fallback.calculateRoute(departureLat, departureLng, arrivalLat, arrivalLng);
        }
    }

    private RouteCalculation parseResponse(String responseBody) {
        if (responseBody == null || responseBody.isBlank()) {
            throw new IllegalStateException("Réponse vide de la Géoplateforme.");
        }

        JsonNode root = objectMapper.readTree(responseBody);
        JsonNode distanceNode = root.path("distance");
        JsonNode durationNode = root.path("duration");
        if (!distanceNode.isNumber() || !durationNode.isNumber()) {
            throw new IllegalStateException("Champs distance ou duration absents ou invalides.");
        }

        double rawDistanceKm = distanceNode.asDouble();
        double rawDurationMinutes = durationNode.asDouble();
        if (rawDistanceKm <= 0 || rawDurationMinutes < 0) {
            throw new IllegalStateException("Valeurs de distance ou durée incohérentes.");
        }

        JsonNode coordinatesNode = root.path("geometry").path("coordinates");
        if (!coordinatesNode.isArray() || coordinatesNode.size() < 2) {
            throw new IllegalStateException("Géométrie d'itinéraire absente ou incomplète.");
        }

        List<RoutePoint> points = new ArrayList<>(coordinatesNode.size());
        for (JsonNode coordinate : coordinatesNode) {
            if (!coordinate.isArray() || coordinate.size() < 2
                    || !coordinate.get(0).isNumber() || !coordinate.get(1).isNumber()) {
                throw new IllegalStateException("Coordonnée GeoJSON invalide dans la géométrie.");
            }
            double lng = coordinate.get(0).asDouble();
            double lat = coordinate.get(1).asDouble();
            points.add(new RoutePoint(lat, lng));
        }

        BigDecimal distanceKm = BigDecimal.valueOf(rawDistanceKm)
                .setScale(2, RoundingMode.HALF_UP)
                .max(RouteCalculation.MIN_DISTANCE_KM);
        int durationMinutes = Math.max(1, (int) Math.round(rawDurationMinutes));
        String routeGeometry = objectMapper.writeValueAsString(points);

        return new RouteCalculation(distanceKm, durationMinutes, routeGeometry, ROUTING_SOURCE);
    }

    private record RoutePoint(double lat, double lng) {
    }
}
