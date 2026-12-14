package fr.trill.covoit.dto;

import fr.trill.covoit.dto.validation.MaxUtf8Bytes;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class RegisterRequest {

    @Schema(example = "etudiant@univ-tlse3.fr")
    @NotBlank(message = "L'adresse email est obligatoire.")
    @Email(message = "L'adresse email est invalide.")
    @Size(max = 255, message = "L'adresse email ne doit pas dépasser 255 caractères.")
    private String email;

    @Schema(example = "MotDePasse123!")
    @NotBlank(message = "Le mot de passe est obligatoire.")
    @Size(min = 8, message = "Le mot de passe doit contenir au moins 8 caractères.")
    @MaxUtf8Bytes
    private String password;

    @Schema(example = "true")
    @NotNull(message = "Vous devez accepter les conditions d'utilisation.")
    @AssertTrue(message = "Vous devez accepter les conditions d'utilisation.")
    private Boolean termsAccepted;
}
