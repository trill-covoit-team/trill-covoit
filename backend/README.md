# TRILL Covoit’ — Backend API

API REST de l’application de covoiturage **TRILL Covoit’**, développée avec **Java 21** et **Spring Boot 4.1.1**.

## Stack technique

- **API** : Java 21, Spring Boot 4.1.1 (WebMVC, Validation, Data JPA)
- **Sécurité** : Spring Security, OAuth2 Resource Server (JWT HS256), BCrypt, refresh tokens rotatifs
- **Base de données** : PostgreSQL 18, migrations SQL versionnées avec Flyway
- **Documentation API** : OpenAPI 3 / Swagger UI (`springdoc-openapi`)
- **Tests** : JUnit 5, MockMvc, H2 en mémoire

## Prérequis & démarrage

- **JDK 21**
- **Docker** (avec Docker Compose) ou une instance PostgreSQL existante

Le backend charge automatiquement le fichier `.env` situé à la racine du dépôt (`../.env`). Après avoir créé `.env` à
partir de `../.env.example`, lancer l’API depuis `backend/` (sous Windows PowerShell, remplacer `./mvnw` par `.\mvnw.cmd`) :

```bash
./mvnw spring-boot:run
```

L’API démarre par défaut sur `http://localhost:8080`. Il est également possible de lancer la classe
`CovoitApiApplication` depuis l’IDE.

## Configuration

Variables d’environnement lues depuis `../.env` (valeurs par défaut et durées configurables dans
`src/main/resources/application.properties`) :

| Variable            | Obligatoire | Défaut                  | Rôle                                                                                                                                   |
|:--------------------|:-----------:|:------------------------|:---------------------------------------------------------------------------------------------------------------------------------------|
| `DOCKER_ENABLED`    |     Non     | `true`                  | Démarre automatiquement PostgreSQL via `../compose.yaml`                                                                               |
| `DB_HOST`           |     Non     | `localhost`             | Hôte PostgreSQL (si `DOCKER_ENABLED=false`)                                                                                            |
| `DB_PORT`           |     Non     | `5432`                  | Port PostgreSQL                                                                                                                        |
| `DB_NAME`           |     Non     | `trillcovoit_db`        | Nom de la base de données                                                                                                              |
| `DB_USER`           |     Non     | `user`                  | Utilisateur PostgreSQL                                                                                                                 |
| `DB_PASSWORD`       |     Non     | `password`              | Mot de passe PostgreSQL                                                                                                                |
| `PUBLIC_BASE_URL`   |     Non     | `http://localhost:8080` | URL de base publique utilisée pour construire les URLs des photos (l’API en local, ou un stockage externe/CDN en production) |
| `JWT_SECRET_BASE64` |   **Oui**   | —                       | Clé HMAC-SHA256 encodée en Base64 (au moins 32 octets décodés)                                                                         |

Générer une clé `JWT_SECRET_BASE64` aléatoire :

```powershell
# Windows (PowerShell)
[Convert]::ToBase64String((1..32 | ForEach-Object { Get-Random -Maximum 256 }))
```

```bash
# Linux / macOS
openssl rand -base64 32
```

## Documentation API (OpenAPI / Swagger)

Une fois le serveur lancé, la documentation complète des routes et des schémas est générée automatiquement et accessible
sans authentification :

- **Swagger UI** : `http://localhost:8080/swagger-ui/index.html`
- **OpenAPI (JSON)** : `http://localhost:8080/v3/api-docs`
- **OpenAPI (YAML)** : `http://localhost:8080/v3/api-docs.yaml`

Pour tester les routes protégées depuis Swagger UI, récupérez un `accessToken` via `POST /auth/login`, puis cliquez sur
**Authorize** et collez le token.

## Choix techniques notables

- **Authentification & sessions** : access tokens JWT stateless (HS256) complétés par des refresh tokens hashés en base,
  à rotation à usage unique avec détection de réutilisation (révocation automatique de la session). En local, les codes
  de vérification d’email sont affichés dans les logs serveur (`LoggingEmailService`) sans envoi SMTP réel.
- **Photos de profil** : validation réelle du contenu image (`ImageIO`, formats JPEG/PNG), limites configurées dans
  `application.properties`, stockage sur disque synchronisé avec le commit/rollback de la transaction JPA et exposition
  publique via `/photos/{fileName}`.
- **Format d’erreur uniforme** : les erreurs métier et de validation retournent un JSON `ErrorResponse` (`code`,
  `message` et `fieldErrors` optionnel). Les requêtes non authentifiées sur une route protégée reçoivent
  `401 Unauthorized` sans corps.
- **Base de données** : les migrations SQL versionnées dans `src/main/resources/db/migration/` sont appliquées
  automatiquement par Flyway au démarrage, avec `spring.jpa.hibernate.ddl-auto=validate` pour garantir la cohérence
  entre le schéma SQL et les entités JPA.

## Tests

Depuis `backend/` :

```bash
./mvnw test
```

Les tests unitaires et d’intégration s’exécutent de façon autonome sur une base **H2 en mémoire** (`MODE=PostgreSQL`),
sans nécessiter Docker ni PostgreSQL.

## Architecture

```text
src/main/java/fr/trill/covoit/
├── config/       # Configuration technique (sécurité, JWT, OpenAPI, ressources statiques, horloge)
├── controller/   # Points d’entrée REST
├── dto/          # Contrats d’entrée/sortie et validateurs personnalisés
├── exception/    # Exceptions métier et gestionnaires globaux (@RestControllerAdvice)
├── model/        # Entités JPA et énumérations
├── repository/   # Accès aux données (Spring Data JPA)
├── security/     # Intégration Spring Security (UserDetailsService, principal)
└── service/      # Logique métier
```
