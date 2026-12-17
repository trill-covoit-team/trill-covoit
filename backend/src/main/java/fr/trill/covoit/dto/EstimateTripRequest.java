package fr.trill.covoit.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@NoArgsConstructor
public class EstimateTripRequest {

    @Schema(example = "43.5832")
    @NotNull(message = "La latitude de départ est obligatoire.")
    @DecimalMin(value = "-90.0", message = "La latitude de départ doit être comprise entre -90 et 90.")
    @DecimalMax(value = "90.0", message = "La latitude de départ doit être comprise entre -90 et 90.")
    private Double departureLat;

    @Schema(example = "1.3457")
    @NotNull(message = "La longitude de départ est obligatoire.")
    @DecimalMin(value = "-180.0", message = "La longitude de départ doit être comprise entre -180 et 180.")
    @DecimalMax(value = "180.0", message = "La longitude de départ doit être comprise entre -180 et 180.")
    private Double departureLng;

    @Schema(example = "43.5702")
    @NotNull(message = "La latitude d'arrivée est obligatoire.")
    @DecimalMin(value = "-90.0", message = "La latitude d'arrivée doit être comprise entre -90 et 90.")
    @DecimalMax(value = "90.0", message = "La latitude d'arrivée doit être comprise entre -90 et 90.")
    private Double arrivalLat;

    @Schema(example = "1.4650")
    @NotNull(message = "La longitude d'arrivée est obligatoire.")
    @DecimalMin(value = "-180.0", message = "La longitude d'arrivée doit être comprise entre -180 et 180.")
    @DecimalMax(value = "180.0", message = "La longitude d'arrivée doit être comprise entre -180 et 180.")
    private Double arrivalLng;

    @Schema(example = "3")
    @NotNull(message = "Le nombre de places proposées est obligatoire.")
    @Positive(message = "Le nombre de places proposées doit être un entier positif.")
    private Integer offeredSeats;
}
