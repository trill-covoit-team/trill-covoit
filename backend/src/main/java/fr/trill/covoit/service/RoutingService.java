package fr.trill.covoit.service;

public interface RoutingService {

    RouteCalculation calculateRoute(double departureLat, double departureLng, double arrivalLat, double arrivalLng);
}
