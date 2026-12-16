package fr.trill.covoit.dto;

import com.fasterxml.jackson.annotation.JsonSetter;
import com.fasterxml.jackson.annotation.Nulls;
import io.swagger.v3.oas.annotations.media.Schema;
import lombok.Data;
import lombok.NoArgsConstructor;
import org.springframework.util.StringUtils;

import java.time.Instant;

@Data
@NoArgsConstructor
public class UpdateTripRequest {

    @Schema(example = "0")
    @JsonSetter(nulls = Nulls.FAIL)
    Long vehicleId;

    @Schema(example = "Place de la Mairie, 31170 Tournefeuille")
    @JsonSetter(nulls = Nulls.FAIL)
    String departureAddress;

    @Schema(example = "43.5832")
    @JsonSetter(nulls = Nulls.FAIL)
    Double departureLat;

    @Schema(example = "1.3457")
    @JsonSetter(nulls = Nulls.FAIL)
    Double departureLng;

    @Schema(example = "133B Avenue de Rangueil, 31400 Toulouse")
    @JsonSetter(nulls = Nulls.FAIL)
    String arrivalAddress;

    @Schema(example = "43.5702")
    @JsonSetter(nulls = Nulls.FAIL)
    Double arrivalLat;

    @Schema(example = "1.4650")
    @JsonSetter(nulls = Nulls.FAIL)
    Double arrivalLng;

    @Schema(example = "15:12:2026 14:00")
    @JsonSetter(nulls = Nulls.FAIL)
    Instant departureDatetime;

    @Schema(example = "5")
    @JsonSetter(nulls = Nulls.FAIL)
    Integer offeredSeats;

    public boolean isEmpty() {
        return this.vehicleId == null &&
                !StringUtils.hasText(this.departureAddress) &&
                this.departureLat == null &&
                this.departureLng == null &&
                !StringUtils.hasText(this.arrivalAddress) &&
                this.arrivalLat == null &&
                this.arrivalLng == null &&
                this.departureDatetime == null &&
                this.offeredSeats == null;
    }
}