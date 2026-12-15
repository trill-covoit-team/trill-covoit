package fr.trill.covoit.service;

import java.math.BigDecimal;

public record TripPricingEstimate(BigDecimal estimatedTotalCost, BigDecimal pricePerSeat, String pricingRule) {
}
