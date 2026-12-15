package fr.trill.covoit.service;

import java.math.BigDecimal;

public record RouteCalculation(BigDecimal distanceKm, int durationMinutes, String routeGeometry, String routingSource) {
}
