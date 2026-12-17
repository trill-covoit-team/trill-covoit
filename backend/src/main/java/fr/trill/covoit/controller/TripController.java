package fr.trill.covoit.controller;

import fr.trill.covoit.config.OpenApiConfig;
import fr.trill.covoit.dto.CreateTripRequest;
import fr.trill.covoit.dto.EstimateTripRequest;
import fr.trill.covoit.dto.EstimateTripResponse;
import fr.trill.covoit.dto.SearchTripsRequest;
import fr.trill.covoit.dto.TripResponse;
import fr.trill.covoit.service.TripService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springdoc.core.annotations.ParameterObject;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Objects;

@RestController
@RequiredArgsConstructor
@Tag(name = "Trajets")
@SecurityRequirement(name = OpenApiConfig.BEARER_AUTH_SCHEME)
public class TripController {

    private final TripService tripService;

    @Operation(summary = "Publier un trajet")
    @PostMapping("/trips")
    public ResponseEntity<TripResponse> createTrip(@AuthenticationPrincipal Jwt jwt,
                                                   @Valid @RequestBody CreateTripRequest request) {
        Long userId = Long.valueOf(Objects.requireNonNull(jwt.getSubject()));
        TripResponse response = tripService.createTrip(userId, request);
        return ResponseEntity.status(HttpStatus.CREATED).body(response);
    }

    @Operation(summary = "Rechercher des trajets disponibles")
    @GetMapping("/trips")
    public ResponseEntity<List<TripResponse>> searchTrips(
            @ParameterObject @Valid @ModelAttribute SearchTripsRequest request) {
        List<TripResponse> response = tripService.searchTrips(request);
        return ResponseEntity.ok(response);
    }

    @Operation(summary = "Consulter un trajet")
    @GetMapping("/trips/{tripId}")
    public ResponseEntity<TripResponse> getTrip(@AuthenticationPrincipal Jwt jwt, @PathVariable Long tripId) {
        Long userId = Long.valueOf(Objects.requireNonNull(jwt.getSubject()));
        TripResponse response = tripService.getTrip(userId, tripId);
        return ResponseEntity.ok(response);
    }

    @Operation(summary = "Lister mes trajets")
    @GetMapping("/users/me/trips")
    public ResponseEntity<List<TripResponse>> getMyTrips(@AuthenticationPrincipal Jwt jwt) {
        Long userId = Long.valueOf(Objects.requireNonNull(jwt.getSubject()));
        List<TripResponse> response = tripService.getMyTrips(userId);
        return ResponseEntity.ok(response);
    }

    @Operation(summary = "Estimer les frais d'un trajet")
    @PostMapping("/trips/estimate")
    public ResponseEntity<EstimateTripResponse> estimateTrip(@Valid @RequestBody EstimateTripRequest request) {
        EstimateTripResponse response = tripService.estimateTrip(request);
        return ResponseEntity.ok(response);
    }
}
