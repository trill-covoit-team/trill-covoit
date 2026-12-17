package fr.trill.covoit.service;

import fr.trill.covoit.dto.CreateTripRequest;
import fr.trill.covoit.dto.EstimateTripRequest;
import fr.trill.covoit.dto.EstimateTripResponse;
import fr.trill.covoit.dto.SearchTripsRequest;
import fr.trill.covoit.dto.TripResponse;
import fr.trill.covoit.exception.InvalidTripLocationsException;
import fr.trill.covoit.exception.TripCapacityExceededException;
import fr.trill.covoit.exception.TripNotFoundException;
import fr.trill.covoit.exception.VehicleNotFoundException;
import fr.trill.covoit.model.AppUser;
import fr.trill.covoit.model.Trip;
import fr.trill.covoit.model.Vehicle;
import fr.trill.covoit.model.enums.TripStatus;
import fr.trill.covoit.repository.AppUserRepository;
import fr.trill.covoit.repository.TripRepository;
import fr.trill.covoit.repository.VehicleRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;

@Service
@RequiredArgsConstructor
public class TripService {

    private static final double MIN_STRAIGHT_LINE_DISTANCE_KM = 0.1;
    static final ZoneId SEARCH_TIME_ZONE = ZoneId.of("Europe/Paris");
    static final int DEFAULT_TIME_MARGIN_MINUTES = 60;
    static final int DEFAULT_MIN_SEATS = 1;
    static final double SHORT_TRIP_THRESHOLD_KM = 15.0;
    static final double SHORT_TRIP_DEFAULT_RADIUS_KM = 2.0;
    static final double LONG_TRIP_DEFAULT_RADIUS_KM = 5.0;

    private final AppUserRepository appUserRepository;
    private final VehicleRepository vehicleRepository;
    private final TripRepository tripRepository;
    private final AppUserService appUserService;
    private final RoutingService routingService;
    private final TripPricingService tripPricingService;
    private final Clock clock;

    private TripResponse toResponse(Trip trip) {
        return TripResponse.builder()
                .tripId(trip.getTripId())
                .departureAddress(trip.getDepartureAddress())
                .departureLat(trip.getDepartureLat())
                .departureLng(trip.getDepartureLng())
                .arrivalAddress(trip.getArrivalAddress())
                .arrivalLat(trip.getArrivalLat())
                .arrivalLng(trip.getArrivalLng())
                .departureDatetime(trip.getDepartureDatetime())
                .offeredSeats(trip.getOfferedSeats())
                .availableSeats(trip.getAvailableSeats())
                .distanceKm(trip.getDistanceKm())
                .durationMinutes(trip.getDurationMinutes())
                .estimatedTotalCost(trip.getEstimatedTotalCost())
                .pricePerSeat(trip.getPricePerSeat())
                .pricingRule(TripPricingService.PRICING_RULE)
                .status(trip.getStatus())
                .driver(appUserService.toPublicResponse(trip.getDriver()))
                .vehicle(VehicleService.toResponse(trip.getVehicle()))
                .build();
    }

    @Transactional
    public TripResponse createTrip(Long userId, CreateTripRequest request) {
        validateLocations(
                request.getDepartureLat(), request.getDepartureLng(),
                request.getArrivalLat(), request.getArrivalLng());

        Long vehicleId = request.getVehicleId();

        Vehicle vehicle = vehicleRepository.findActiveByVehicleIdAndUserId(vehicleId, userId)
                .orElseThrow(VehicleNotFoundException::new);

        if (request.getOfferedSeats() > vehicle.getPassengerCapacity()) {
            throw new TripCapacityExceededException();
        }

        AppUser driver = appUserRepository.findById(userId)
                .orElseThrow(() -> new IllegalStateException("Utilisateur introuvable pour le véhicule " + vehicleId));

        RouteCalculation route = routingService.calculateRoute(
                request.getDepartureLat(), request.getDepartureLng(),
                request.getArrivalLat(), request.getArrivalLng());
        TripPricingEstimate pricing = tripPricingService.estimate(route.distanceKm(), request.getOfferedSeats());

        Trip trip = Trip.builder()
                .departureAddress(request.getDepartureAddress())
                .departureLat(request.getDepartureLat())
                .departureLng(request.getDepartureLng())
                .arrivalAddress(request.getArrivalAddress())
                .arrivalLat(request.getArrivalLat())
                .arrivalLng(request.getArrivalLng())
                .departureDatetime(request.getDepartureDatetime())
                .offeredSeats(request.getOfferedSeats())
                .availableSeats(request.getOfferedSeats())
                .distanceKm(route.distanceKm())
                .durationMinutes(route.durationMinutes())
                .routeGeometry(route.routeGeometry())
                .estimatedTotalCost(pricing.estimatedTotalCost())
                .pricePerSeat(pricing.pricePerSeat())
                .status(TripStatus.PUBLISHED)
                .vehicle(vehicle)
                .driver(driver)
                .build();

        Trip savedTrip = tripRepository.save(trip);

        return toResponse(savedTrip);
    }

    @Transactional(readOnly = true)
    public TripResponse getTrip(Long userId, Long tripId) {
        Trip trip = tripRepository.findById(tripId)
                .orElseThrow(TripNotFoundException::new);

        if (trip.getStatus() != TripStatus.PUBLISHED && !trip.getDriver().getUserId().equals(userId)) {
            throw new TripNotFoundException();
        }

        return toResponse(trip);
    }

    @Transactional(readOnly = true)
    public List<TripResponse> getMyTrips(Long userId) {
        List<Trip> trips = tripRepository.findByDriver_UserIdOrderByDepartureDatetimeDesc(userId);

        return trips.stream()
                .map(this::toResponse)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<TripResponse> searchTrips(SearchTripsRequest request) {
        Instant now = clock.instant();
        SearchTimeWindow timeWindow = resolveSearchTimeWindow(request);
        if (!timeWindow.end().isAfter(now)) {
            return List.of();
        }

        double radiusKm = resolveSearchRadiusKm(request);
        int minSeats = request.getMinSeats() != null ? request.getMinSeats() : DEFAULT_MIN_SEATS;

        List<Trip> trips = tripRepository.searchAvailableTrips(
                TripStatus.PUBLISHED,
                now,
                timeWindow.start(),
                timeWindow.end(),
                timeWindow.inclusiveEnd(),
                minSeats,
                request.getMaxPrice(),
                request.getDepartureLat(),
                request.getDepartureLng(),
                request.getArrivalLat(),
                request.getArrivalLng(),
                radiusKm
        );

        return trips.stream()
                .map(this::toResponse)
                .toList();
    }

    public EstimateTripResponse estimateTrip(EstimateTripRequest request) {
        validateLocations(
                request.getDepartureLat(), request.getDepartureLng(),
                request.getArrivalLat(), request.getArrivalLng());

        RouteCalculation route = routingService.calculateRoute(
                request.getDepartureLat(), request.getDepartureLng(),
                request.getArrivalLat(), request.getArrivalLng());
        TripPricingEstimate pricing = tripPricingService.estimate(route.distanceKm(), request.getOfferedSeats());

        return EstimateTripResponse.builder()
                .distanceKm(route.distanceKm())
                .durationMinutes(route.durationMinutes())
                .estimatedTotalCost(pricing.estimatedTotalCost())
                .pricePerSeat(pricing.pricePerSeat())
                .pricingRule(pricing.pricingRule())
                .build();
    }

    double resolveSearchRadiusKm(SearchTripsRequest request) {
        if (request.getRadiusKm() != null) {
            return request.getRadiusKm();
        }

        double directDistanceKm = HaversineRoutingService.haversineKm(
                request.getDepartureLat(), request.getDepartureLng(),
                request.getArrivalLat(), request.getArrivalLng());

        return directDistanceKm < SHORT_TRIP_THRESHOLD_KM
                ? SHORT_TRIP_DEFAULT_RADIUS_KM
                : LONG_TRIP_DEFAULT_RADIUS_KM;
    }

    SearchTimeWindow resolveSearchTimeWindow(SearchTripsRequest request) {
        if (request.getDepartureTime() == null) {
            Instant startOfDay = request.getDate().atStartOfDay(SEARCH_TIME_ZONE).toInstant();
            Instant nextDayStart = request.getDate().plusDays(1).atStartOfDay(SEARCH_TIME_ZONE).toInstant();
            return new SearchTimeWindow(startOfDay, nextDayStart, false);
        }

        int marginMinutes = request.getTimeMarginMinutes() != null
                ? request.getTimeMarginMinutes()
                : DEFAULT_TIME_MARGIN_MINUTES;
        ZonedDateTime target = ZonedDateTime.of(request.getDate(), request.getDepartureTime(), SEARCH_TIME_ZONE);
        return new SearchTimeWindow(
                target.minusMinutes(marginMinutes).toInstant(),
                target.plusMinutes(marginMinutes).toInstant(),
                true
        );
    }

    private void validateLocations(double departureLat, double departureLng, double arrivalLat, double arrivalLng) {
        double straightLineKm = HaversineRoutingService.haversineKm(
                departureLat, departureLng, arrivalLat, arrivalLng);
        if (straightLineKm < MIN_STRAIGHT_LINE_DISTANCE_KM) {
            throw new InvalidTripLocationsException();
        }
    }

    record SearchTimeWindow(Instant start, Instant end, boolean inclusiveEnd) {
    }
}
