package fr.trill.covoit.controller;

import fr.trill.covoit.config.OpenApiConfig;
import fr.trill.covoit.dto.CreateVehicleRequest;
import fr.trill.covoit.dto.UpdateVehicleRequest;
import fr.trill.covoit.dto.VehicleResponse;
import fr.trill.covoit.service.VehicleService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Objects;

@RestController
@RequestMapping("/users/me/vehicles")
@RequiredArgsConstructor
@Tag(name = "Véhicules")
@SecurityRequirement(name = OpenApiConfig.BEARER_AUTH_SCHEME)
public class VehicleController {

    private final VehicleService vehicleService;

    @Operation(summary = "Ajouter un véhicule")
    @PostMapping
    public ResponseEntity<VehicleResponse> createVehicle(@AuthenticationPrincipal Jwt jwt,
                                                         @Valid @RequestBody CreateVehicleRequest request) {
        Long userId = Long.valueOf(Objects.requireNonNull(jwt.getSubject()));
        VehicleResponse response = vehicleService.createVehicle(userId, request);
        return ResponseEntity.status(HttpStatus.CREATED).body(response);
    }

    @Operation(summary = "Lister mes véhicules actifs")
    @GetMapping
    public ResponseEntity<List<VehicleResponse>> getUserVehicles(@AuthenticationPrincipal Jwt jwt) {
        Long userId = Long.valueOf(Objects.requireNonNull(jwt.getSubject()));
        List<VehicleResponse> response = vehicleService.getUserVehicles(userId);
        return ResponseEntity.ok(response);
    }

    @Operation(summary = "Modifier un véhicule")
    @PatchMapping("/{vehicleId}")
    public ResponseEntity<VehicleResponse> updateVehicle(@AuthenticationPrincipal Jwt jwt,
                                                         @PathVariable Long vehicleId,
                                                         @Valid @RequestBody UpdateVehicleRequest request) {
        Long userId = Long.valueOf(Objects.requireNonNull(jwt.getSubject()));
        VehicleResponse response = vehicleService.updateVehicle(userId, vehicleId, request);
        return ResponseEntity.ok(response);
    }

    @Operation(summary = "Supprimer un véhicule")
    @DeleteMapping("/{vehicleId}")
    public ResponseEntity<Void> deleteVehicle(@AuthenticationPrincipal Jwt jwt,
                                              @PathVariable Long vehicleId) {
        Long userId = Long.valueOf(Objects.requireNonNull(jwt.getSubject()));
        vehicleService.deleteVehicle(userId, vehicleId);
        return ResponseEntity.noContent().build();
    }
}
