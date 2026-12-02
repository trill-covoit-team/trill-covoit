package fr.trill.covoit.dto;

import fr.trill.covoit.dto.validation.MaxUtf8Bytes;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class LoginRequest {

    @Schema(example = "etudiant@univ-tlse3.fr")
    @NotBlank(message = "L'adresse email est obligatoire.")
    @Email(message = "L'adresse email est invalide.")
    private String email;

    @Schema(example = "MotDePasse123!")
    @NotBlank(message = "Le mot de passe est obligatoire.")
    @MaxUtf8Bytes
    private String password;
}
