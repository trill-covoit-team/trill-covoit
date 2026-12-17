package fr.trill.covoit.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.*;
import lombok.Data;
import lombok.NoArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;

@Data
@NoArgsConstructor
public class SearchTripsRequest {

    @Schema(example = "43.5832", description = "Latitude du point de départ recherché")
    @NotNull(message = "La latitude de départ est obligatoire.")
    @DecimalMin(value = "-90.0", message = "La latitude de départ doit être comprise entre -90 et 90.")
    @DecimalMax(value = "90.0", message = "La latitude de départ doit être comprise entre -90 et 90.")
    private Double departureLat;

    @Schema(example = "1.3457", description = "Longitude du point de départ recherché")
    @NotNull(message = "La longitude de départ est obligatoire.")
    @DecimalMin(value = "-180.0", message = "La longitude de départ doit être comprise entre -180 et 180.")
    @DecimalMax(value = "180.0", message = "La longitude de départ doit être comprise entre -180 et 180.")
    private Double departureLng;

    @Schema(example = "43.5702", description = "Latitude du point d'arrivée recherché")
    @NotNull(message = "La latitude d'arrivée est obligatoire.")
    @DecimalMin(value = "-90.0", message = "La latitude d'arrivée doit être comprise entre -90 et 90.")
    @DecimalMax(value = "90.0", message = "La latitude d'arrivée doit être comprise entre -90 et 90.")
    private Double arrivalLat;

    @Schema(example = "1.4650", description = "Longitude du point d'arrivée recherché")
    @NotNull(message = "La longitude d'arrivée est obligatoire.")
    @DecimalMin(value = "-180.0", message = "La longitude d'arrivée doit être comprise entre -180 et 180.")
    @DecimalMax(value = "180.0", message = "La longitude d'arrivée doit être comprise entre -180 et 180.")
    private Double arrivalLng;

    @Schema(example = "2027-01-15", description = "Date souhaitée du trajet (fuseau Europe/Paris)")
    @NotNull(message = "La date du trajet est obligatoire.")
    @DateTimeFormat(iso = DateTimeFormat.ISO.DATE)
    private LocalDate date;

    @Schema(example = "08:00", type = "string", pattern = "^\\d{2}:\\d{2}$", description = "Heure de départ souhaitée (HH:mm)")
    @DateTimeFormat(pattern = "HH:mm")
    private LocalTime departureTime;

    @Schema(example = "60", description = "Marge horaire en minutes autour de departureTime (défaut 60, ignoré sans heure)")
    @Min(value = 0, message = "La marge horaire doit être comprise entre 0 et 720 minutes.")
    @Max(value = 720, message = "La marge horaire doit être comprise entre 0 et 720 minutes.")
    private Integer timeMarginMinutes;

    @Schema(example = "2.0", description = "Rayon maximal en km autour du départ et de l'arrivée (0.5 à 50)")
    @DecimalMin(value = "0.5", message = "Le rayon de recherche doit être compris entre 0,5 et 50 km.")
    @DecimalMax(value = "50.0", message = "Le rayon de recherche doit être compris entre 0,5 et 50 km.")
    private Double radiusKm;

    @Schema(example = "5.00", description = "Prix maximal par passager en euros")
    @DecimalMin(value = "0.0", message = "Le prix maximal doit être supérieur ou égal à 0.")
    private BigDecimal maxPrice;

    @Schema(example = "1", description = "Nombre minimal de places disponibles (défaut 1)")
    @Min(value = 1, message = "Le nombre minimal de places doit être supérieur ou égal à 1.")
    private Integer minSeats;
}
