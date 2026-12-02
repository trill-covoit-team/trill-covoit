package fr.trill.covoit.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class VerifyEmailRequest {

    @Schema(example = "etudiant@univ-tlse3.fr")
    @NotBlank(message = "L'adresse email est obligatoire.")
    @Email(message = "L'adresse email est invalide.")
    private String email;

    @Schema(example = "123456")
    @NotBlank(message = "Le code de validation est obligatoire.")
    @Pattern(regexp = "^\\d{6}$", message = "Le code de validation doit contenir exactement 6 chiffres.")
    private String code;
}
