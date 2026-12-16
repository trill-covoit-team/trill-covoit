package fr.trill.covoit.service;

import fr.trill.covoit.dto.CreateTripRequest;
import fr.trill.covoit.dto.TripResponse;
import fr.trill.covoit.dto.UpdateTripRequest;
import fr.trill.covoit.exception.*;
import fr.trill.covoit.model.AppUser;
import fr.trill.covoit.model.Trip;
import fr.trill.covoit.model.Vehicle;
import fr.trill.covoit.model.enums.TripStatus;
import fr.trill.covoit.repository.AppUserRepository;
import fr.trill.covoit.repository.TripRepository;
import fr.trill.covoit.repository.VehicleRepository;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@RequiredArgsConstructor
public class TripService {

    private static final double MIN_STRAIGHT_LINE_DISTANCE_KM = 0.1;

    private final AppUserRepository appUserRepository;
    private final VehicleRepository vehicleRepository;
    private final TripRepository tripRepository;
    private final AppUserService appUserService;
    private final RoutingService routingService;
    private final TripPricingService tripPricingService;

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
        double straightLineKm = HaversineRoutingService.haversineKm(
                request.getDepartureLat(), request.getDepartureLng(),
                request.getArrivalLat(), request.getArrivalLng());
        if (straightLineKm < MIN_STRAIGHT_LINE_DISTANCE_KM) {
            throw new InvalidTripLocationsException();
        }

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

    @Transactional
    public TripResponse updateTrip(Long userId, Long tripId, @Valid UpdateTripRequest request) {
        Trip trip = tripRepository.findById(tripId).orElseThrow(TripNotFoundException::new);

        if (request.isEmpty()) {
            throw new EmptyUpdateException();
        }
        if (!userId.equals(trip.getDriver().getUserId())) {
            throw new NotDriverTripException();
        }
        if (trip.getStatus() == TripStatus.CANCELLED || trip.getStatus() == TripStatus.COMPLETED) {
            throw new TripNotModifiableException();
        }
        if (trip.getAvailableSeats() < trip.getOfferedSeats()) {
            throw new TripHasConfirmedBookingsException();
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
}
