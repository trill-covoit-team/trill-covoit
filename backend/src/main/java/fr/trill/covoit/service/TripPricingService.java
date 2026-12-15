package fr.trill.covoit.service;

import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;

@Service
public class TripPricingService {

    public static final BigDecimal RATE_PER_KM = new BigDecimal("0.20");
    public static final BigDecimal MIN_PRICE_PER_SEAT = new BigDecimal("0.50");
    public static final String PRICING_RULE =
            "0,20 €/km (hors péages), réparti entre le conducteur et les places proposées (minimum 0,50 €).";

    public TripPricingEstimate estimate(BigDecimal distanceKm, int offeredSeats) {
        BigDecimal estimatedTotalCost = distanceKm
                .multiply(RATE_PER_KM)
                .setScale(2, RoundingMode.HALF_UP);

        // Le conducteur paie sa propre part : répartition sur (1 + offeredSeats).
        BigDecimal shareCount = BigDecimal.valueOf(1L + offeredSeats);
        BigDecimal rawSeatPrice = estimatedTotalCost.divide(shareCount, 2, RoundingMode.HALF_UP);
        BigDecimal pricePerSeat = rawSeatPrice.max(MIN_PRICE_PER_SEAT);

        return new TripPricingEstimate(estimatedTotalCost, pricePerSeat, PRICING_RULE);
    }
}
