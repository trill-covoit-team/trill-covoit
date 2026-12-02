package fr.trill.covoit.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Getter;

@Getter
@AllArgsConstructor
public class RefreshTokenRequest {

    @Schema(example = "votre_refresh_token")
    @NotBlank(message = "Le refresh token est obligatoire.")
    private String refreshToken;
}
