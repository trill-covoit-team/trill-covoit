package fr.trill.covoit.service;

import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;

@Service
public class HaversineRoutingService implements RoutingService {

    public static final String ROUTING_SOURCE = "FALLBACK_HAVERSINE";
    private static final double EARTH_RADIUS_KM = 6371.0;
    private static final double ROAD_DETOUR_FACTOR = 1.25;
    private static final double AVERAGE_SPEED_KMH = 45.0;
    private static final BigDecimal MIN_DISTANCE_KM = new BigDecimal("0.10");

    public static double haversineKm(double lat1, double lng1, double lat2, double lng2) {
        double dLat = Math.toRadians(lat2 - lat1);
        double dLng = Math.toRadians(lng2 - lng1);
        double a = Math.min(1.0, Math.pow(Math.sin(dLat / 2), 2)
                + Math.cos(Math.toRadians(lat1))
                * Math.cos(Math.toRadians(lat2))
                * Math.pow(Math.sin(dLng / 2), 2));
        double c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
        return EARTH_RADIUS_KM * c;
    }

    @Override
    public RouteCalculation calculateRoute(double departureLat, double departureLng, double arrivalLat, double arrivalLng) {
        double estimatedRoadKm = haversineKm(departureLat, departureLng, arrivalLat, arrivalLng) * ROAD_DETOUR_FACTOR;
        BigDecimal distanceKm = BigDecimal.valueOf(estimatedRoadKm)
                .setScale(2, RoundingMode.HALF_UP)
                .max(MIN_DISTANCE_KM);
        int durationMinutes = Math.max(1, (int) Math.round((distanceKm.doubleValue() / AVERAGE_SPEED_KMH) * 60.0));

        // L'implémentation de secours n'inclut pas de tracé routier détaillé.
        return new RouteCalculation(distanceKm, durationMinutes, null, ROUTING_SOURCE);
    }
}
