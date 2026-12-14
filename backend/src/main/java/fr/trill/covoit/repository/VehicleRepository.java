package fr.trill.covoit.repository;

import fr.trill.covoit.model.Vehicle;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface VehicleRepository extends JpaRepository<Vehicle, Long> {

    @Query("select v from Vehicle v where v.user.userId = :userId and v.active = true order by v.vehicleId asc")
    List<Vehicle> findAllActiveByUserId(@Param("userId") Long userId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select v from Vehicle v where v.vehicleId = :vehicleId and v.user.userId = :userId and v.active = true")
    Optional<Vehicle> findActiveByVehicleIdAndUserId(@Param("vehicleId") Long vehicleId, @Param("userId") Long userId);
}
