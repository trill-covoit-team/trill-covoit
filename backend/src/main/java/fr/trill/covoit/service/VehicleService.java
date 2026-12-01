package fr.trill.covoit.service;

import fr.trill.covoit.dto.CreateVehicleRequest;
import fr.trill.covoit.dto.UpdateVehicleRequest;
import fr.trill.covoit.dto.VehicleResponse;
import fr.trill.covoit.exception.*;
import fr.trill.covoit.model.AppUser;
import fr.trill.covoit.model.Vehicle;
import fr.trill.covoit.model.enums.TripStatus;
import fr.trill.covoit.repository.AppUserRepository;
import fr.trill.covoit.repository.TripRepository;
import fr.trill.covoit.repository.VehicleRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@RequiredArgsConstructor
public class VehicleService {

    private final AppUserRepository appUserRepository;
    private final VehicleRepository vehicleRepository;
    private final TripRepository tripRepository;

    public static VehicleResponse toResponse(Vehicle vehicle) {
        return VehicleResponse.builder()
                .vehicleId(vehicle.getVehicleId())
                .brand(vehicle.getBrand())
                .model(vehicle.getModel())
                .passengerCapacity(vehicle.getPassengerCapacity())
                .build();
    }

    @Transactional
    public VehicleResponse createVehicle(Long userId, CreateVehicleRequest request) {
        AppUser user = appUserRepository.findById(userId)
                .orElseThrow(AuthenticatedUserNotFoundException::new);

        Vehicle vehicle = Vehicle.builder()
                .brand(request.getBrand())
                .model(request.getModel())
                .passengerCapacity(request.getPassengerCapacity())
                .user(user)
                .build();

        Vehicle savedVehicle = vehicleRepository.save(vehicle);

        return VehicleService.toResponse(savedVehicle);
    }

    @Transactional(readOnly = true)
    public List<VehicleResponse> getUserVehicles(Long userId) {
        List<Vehicle> vehicles = vehicleRepository.findAllActiveByUserId(userId);

        return vehicles.stream()
                .map(VehicleService::toResponse)
                .toList();
    }

    @Transactional
    public VehicleResponse updateVehicle(Long userId, Long vehicleId, UpdateVehicleRequest request) {
        if (request.getBrand() == null && request.getModel() == null && request.getPassengerCapacity() == null) {
            throw new EmptyUpdateException();
        }

        Vehicle vehicle = vehicleRepository.findActiveByVehicleIdAndUserId(vehicleId, userId)
                .orElseThrow(VehicleNotFoundException::new);

        // Le véhicule doit conserver assez de places pour les trajets publiés.
        // Les trajets terminés ou annulés ne bloquent pas la modification du véhicule.
        if (request.getPassengerCapacity() != null
                && tripRepository.existsByVehicleAndStatusAndOfferedSeatsGreaterThan(
                vehicle, TripStatus.PUBLISHED, request.getPassengerCapacity())) {
            throw new VehicleCapacityConflictException();
        }

        if (request.getBrand() != null) {
            vehicle.setBrand(request.getBrand());
        }

        if (request.getModel() != null) {
            vehicle.setModel(request.getModel());
        }

        if (request.getPassengerCapacity() != null) {
            vehicle.setPassengerCapacity(request.getPassengerCapacity());
        }

        Vehicle updatedVehicle = vehicleRepository.save(vehicle);

        return VehicleService.toResponse(updatedVehicle);
    }

    @Transactional
    public void deleteVehicle(Long userId, Long vehicleId) {
        Vehicle vehicle = vehicleRepository.findActiveByVehicleIdAndUserId(vehicleId, userId)
                .orElseThrow(VehicleNotFoundException::new);

        if (tripRepository.existsByVehicleAndStatus(vehicle, TripStatus.PUBLISHED)) {
            throw new VehicleInUseException();
        }

        vehicle.setActive(false);
        vehicleRepository.save(vehicle);
    }
}
