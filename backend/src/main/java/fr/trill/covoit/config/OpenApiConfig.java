package fr.trill.covoit.config;

import io.swagger.v3.oas.models.Components;
import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.security.SecurityScheme;
import io.swagger.v3.oas.models.tags.Tag;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.util.List;

@Configuration
public class OpenApiConfig {

    public static final String BEARER_AUTH_SCHEME = "bearerAuth";

    @Bean
    public OpenAPI covoitOpenAPI() {
        return new OpenAPI()
                .info(new Info()
                        .title("TRILL Covoit' API")
                        .version("v1")
                        .description("API REST de l'application de covoiturage TRILL Covoit'. "
                                + "Utilisez POST /auth/login pour obtenir un JWT, puis cliquez sur Authorize."))
                .tags(List.of(
                        new Tag().name("Authentification").description("Inscription, validation d'email, connexion et gestion des tokens"),
                        new Tag().name("Profil utilisateur").description("Consultation et modification du profil connecté et de sa photo"),
                        new Tag().name("Véhicules").description("Gestion des véhicules de l'utilisateur connecté"),
                        new Tag().name("Trajets").description("Publication et consultation des trajets de covoiturage")
                ))
                .components(new Components()
                        .addSecuritySchemes(BEARER_AUTH_SCHEME, new SecurityScheme()
                                .type(SecurityScheme.Type.HTTP)
                                .scheme("bearer")
                                .bearerFormat("JWT")
                                .description("Collez ici le token d'accès (accessToken) sans le préfixe Bearer.")));
    }
}
