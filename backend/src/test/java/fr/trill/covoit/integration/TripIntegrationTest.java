package fr.trill.covoit.integration;

import fr.trill.covoit.model.AppUser;
import fr.trill.covoit.model.Trip;
import fr.trill.covoit.model.Vehicle;
import fr.trill.covoit.model.enums.TripStatus;
import fr.trill.covoit.repository.AppUserRepository;
import fr.trill.covoit.repository.TripRepository;
import fr.trill.covoit.repository.VehicleRepository;
import fr.trill.covoit.service.AccessTokenService;
import fr.trill.covoit.service.TripPricingService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.EnumSource;
import org.junit.jupiter.params.provider.MethodSource;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.node.ObjectNode;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.stream.Stream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest(properties = {
        "spring.datasource.url=jdbc:h2:mem:trip-testdb;DB_CLOSE_DELAY=-1;MODE=PostgreSQL"
})
@AutoConfigureMockMvc
class TripIntegrationTest {

    private static final String TRIPS_ENDPOINT = "/trips";
    private static final String MY_TRIPS_ENDPOINT = "/users/me/trips";
    private static final String ESTIMATE_TRIP_ENDPOINT = "/trips/estimate";

    @Autowired
    private MockMvc mockMvc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private AppUserRepository userRepository;
    @Autowired
    private VehicleRepository vehicleRepository;
    @Autowired
    private TripRepository tripRepository;
    @Autowired
    private AccessTokenService accessTokenService;
    @Autowired
    private PlatformTransactionManager transactionManager;

    private static Stream<Arguments> invalidTripRequests() {
        String oversizedAddress = "\"" + "A".repeat(256) + "\"";
        return Stream.of(
                Arguments.of("vehicleId", "null", "VALIDATION_ERROR"),
                Arguments.of("vehicleId", "0", "VALIDATION_ERROR"),
                Arguments.of("departureAddress", "\"   \"", "VALIDATION_ERROR"),
                Arguments.of("arrivalAddress", "\"   \"", "VALIDATION_ERROR"),
                Arguments.of("departureAddress", oversizedAddress, "VALIDATION_ERROR"),
                Arguments.of("arrivalAddress", oversizedAddress, "VALIDATION_ERROR"),
                Arguments.of("departureLat", "null", "VALIDATION_ERROR"),
                Arguments.of("departureLat", "-91.0", "VALIDATION_ERROR"),
                Arguments.of("departureLat", "91.0", "VALIDATION_ERROR"),
                Arguments.of("departureLng", "null", "VALIDATION_ERROR"),
                Arguments.of("departureLng", "-181.0", "VALIDATION_ERROR"),
                Arguments.of("departureLng", "181.0", "VALIDATION_ERROR"),
                Arguments.of("arrivalLat", "null", "VALIDATION_ERROR"),
                Arguments.of("arrivalLat", "95.0", "VALIDATION_ERROR"),
                Arguments.of("arrivalLng", "null", "VALIDATION_ERROR"),
                Arguments.of("arrivalLng", "185.0", "VALIDATION_ERROR"),
                Arguments.of("offeredSeats", "null", "VALIDATION_ERROR"),
                Arguments.of("offeredSeats", "0", "VALIDATION_ERROR"),
                Arguments.of("departureDatetime", "null", "VALIDATION_ERROR"),
                Arguments.of("departureDatetime", "\"demain\"", "INVALID_REQUEST_BODY"),
                Arguments.of("offeredSeats", "2.5", "INVALID_REQUEST_BODY")
        );
    }

    private static Stream<Arguments> invalidEstimateRequests() {
        return Stream.of(
                Arguments.of("departureLat", "null", "VALIDATION_ERROR"),
                Arguments.of("departureLat", "-91.0", "VALIDATION_ERROR"),
                Arguments.of("departureLat", "91.0", "VALIDATION_ERROR"),
                Arguments.of("departureLng", "null", "VALIDATION_ERROR"),
                Arguments.of("departureLng", "-181.0", "VALIDATION_ERROR"),
                Arguments.of("departureLng", "181.0", "VALIDATION_ERROR"),
                Arguments.of("arrivalLat", "null", "VALIDATION_ERROR"),
                Arguments.of("arrivalLat", "-95.0", "VALIDATION_ERROR"),
                Arguments.of("arrivalLat", "95.0", "VALIDATION_ERROR"),
                Arguments.of("arrivalLng", "null", "VALIDATION_ERROR"),
                Arguments.of("arrivalLng", "-185.0", "VALIDATION_ERROR"),
                Arguments.of("arrivalLng", "185.0", "VALIDATION_ERROR"),
                Arguments.of("offeredSeats", "null", "VALIDATION_ERROR"),
                Arguments.of("offeredSeats", "0", "VALIDATION_ERROR"),
                Arguments.of("offeredSeats", "-1", "VALIDATION_ERROR"),
                Arguments.of("offeredSeats", "2.5", "INVALID_REQUEST_BODY")
        );
    }

    private static Stream<Arguments> allowedTripReads() {
        return Stream.of(
                Arguments.of(TripStatus.PUBLISHED, true),
                Arguments.of(TripStatus.PUBLISHED, false),
                Arguments.of(TripStatus.CANCELLED, true),
                Arguments.of(TripStatus.COMPLETED, true)
        );
    }

    @AfterEach
    void cleanDatabase() {
        tripRepository.deleteAllInBatch();
        vehicleRepository.deleteAllInBatch();
        userRepository.deleteAllInBatch();
    }

    @ParameterizedTest(name = "{0} places proposées sur 4")
    @ValueSource(ints = {3, 4})
    @DisplayName("La création enregistre le trajet et renvoie uniquement les informations publiques")
    void createTrip_WithValidRequest_Returns201AndPersistsTrip(int offeredSeats) throws Exception {
        createVerifiedUser("autre@univ-tlse3.fr");
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        Instant departure = futureDeparture();
        ObjectNode request = validRequest(vehicle.getVehicleId(), departure);
        request.put("offeredSeats", offeredSeats);

        var result = sendRequest(driver, request)
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.tripId").isNumber())
                .andExpect(jsonPath("$.departureAddress").value("Place de la Mairie, 31170 Tournefeuille"))
                .andExpect(jsonPath("$.departureLat").value(43.5832))
                .andExpect(jsonPath("$.departureLng").value(1.3457))
                .andExpect(jsonPath("$.arrivalAddress").value("133B Avenue de Rangueil, 31400 Toulouse"))
                .andExpect(jsonPath("$.arrivalLat").value(43.5702))
                .andExpect(jsonPath("$.arrivalLng").value(1.4650))
                .andExpect(jsonPath("$.offeredSeats").value(offeredSeats))
                .andExpect(jsonPath("$.availableSeats").value(offeredSeats))
                .andExpect(jsonPath("$.distanceKm").isNumber())
                .andExpect(jsonPath("$.durationMinutes").isNumber())
                .andExpect(jsonPath("$.estimatedTotalCost").isNumber())
                .andExpect(jsonPath("$.pricePerSeat").isNumber())
                .andExpect(jsonPath("$.pricingRule").isNotEmpty())
                .andExpect(jsonPath("$.status").value("PUBLISHED"))
                .andReturn();

        JsonNode response = objectMapper.readTree(result.getResponse().getContentAsString());
        long tripId = response.get("tripId").asLong();
        assertThat(tripId).isPositive();
        assertThat(Instant.parse(response.get("departureDatetime").asString())).isEqualTo(departure);
        assertPublicDriver(response.get("driver"), driver);
        JsonNode responseVehicle = response.get("vehicle");
        assertThat(responseVehicle.get("vehicleId").asLong()).isEqualTo(vehicle.getVehicleId());
        assertThat(responseVehicle.get("brand").asString()).isEqualTo("Renault");
        assertThat(responseVehicle.get("model").asString()).isEqualTo("Clio");
        assertThat(responseVehicle.get("passengerCapacity").asInt()).isEqualTo(4);

        assertThat(tripRepository.count()).isEqualTo(1);
        assertPersistedTrip(tripId, driver, vehicle, departure, offeredSeats,
                "Place de la Mairie, 31170 Tournefeuille", "133B Avenue de Rangueil, 31400 Toulouse");
    }

    @Test
    @DisplayName("Les adresses de 255 caractères sont acceptées et conservées")
    void createTrip_WithMaximumLengthAddresses_Returns201AndPreservesAddresses() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        Instant departure = futureDeparture();
        String departureAddress = "D".repeat(255);
        String arrivalAddress = "A".repeat(255);
        ObjectNode request = validRequest(vehicle.getVehicleId(), departure);
        request.put("departureAddress", departureAddress);
        request.put("arrivalAddress", arrivalAddress);

        var result = sendRequest(driver, request)
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.departureAddress").value(departureAddress))
                .andExpect(jsonPath("$.arrivalAddress").value(arrivalAddress))
                .andReturn();

        long tripId = objectMapper.readTree(result.getResponse().getContentAsString()).get("tripId").asLong();
        assertThat(tripRepository.count()).isEqualTo(1);
        assertPersistedTrip(tripId, driver, vehicle, departure, 3, departureAddress, arrivalAddress);
    }

    @Test
    @DisplayName("Proposer une place de trop est refusé sans créer de trajet")
    void createTrip_WithTooManySeats_Returns409WithoutSaving() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        ObjectNode request = validRequest(vehicle.getVehicleId(), futureDeparture());
        request.put("offeredSeats", 5);

        sendRequest(driver, request)
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("TRIP_CAPACITY_EXCEEDED"));

        assertThat(tripRepository.count()).isZero();
    }

    @ParameterizedTest(name = "{0}")
    @EnumSource(UnavailableVehicle.class)
    @DisplayName("Un véhicule absent, inactif ou appartenant à un autre utilisateur est refusé")
    void createTrip_WithUnavailableVehicle_Returns404WithoutSaving(UnavailableVehicle unavailable) throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        AppUser owner = unavailable == UnavailableVehicle.OTHER_OWNER
                ? createVerifiedUser("autre@univ-tlse3.fr") : driver;
        Vehicle vehicle = createVehicle(owner, unavailable != UnavailableVehicle.INACTIVE);
        long vehicleId = unavailable == UnavailableVehicle.MISSING ? Long.MAX_VALUE : vehicle.getVehicleId();

        sendRequest(driver, validRequest(vehicleId, futureDeparture()))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("VEHICLE_NOT_FOUND"));

        assertThat(tripRepository.count()).isZero();
    }

    @ParameterizedTest(name = "{0} = {1}")
    @MethodSource("invalidTripRequests")
    @DisplayName("Les contraintes du DTO sont appliquées avant toute création")
    void createTrip_WithInvalidRequest_Returns400WithoutSaving(
            String field, String invalidJsonValue, String expectedCode) throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        ObjectNode request = validRequest(vehicle.getVehicleId(), futureDeparture());
        request.set(field, objectMapper.readTree(invalidJsonValue));

        var response = sendRequest(driver, request)
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value(expectedCode));

        if ("VALIDATION_ERROR".equals(expectedCode)) {
            response.andExpect(jsonPath("$.fieldErrors." + field).isNotEmpty());
        }

        assertThat(tripRepository.count()).isZero();
    }

    @Test
    @DisplayName("Un départ et une arrivée identiques ou trop proches sont refusés sans créer de trajet")
    void createTrip_WithSameLocations_Returns400WithoutSaving() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        ObjectNode request = validRequest(vehicle.getVehicleId(), futureDeparture());
        request.put("arrivalLat", 43.5832);
        request.put("arrivalLng", 1.3457);

        sendRequest(driver, request)
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));

        assertThat(tripRepository.count()).isZero();
    }

    @Test
    @DisplayName("Un départ passé est refusé avec une erreur sur la date")
    void createTrip_WithPastDeparture_Returns400WithoutSaving() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);

        sendRequest(driver, validRequest(vehicle.getVehicleId(), Instant.now().minus(2, ChronoUnit.DAYS)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"))
                .andExpect(jsonPath("$.fieldErrors.departureDatetime").isNotEmpty());

        assertThat(tripRepository.count()).isZero();
    }

    @Test
    @DisplayName("La création exige une authentification")
    void createTrip_WithoutToken_Returns401WithoutSaving() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);

        mockMvc.perform(post(TRIPS_ENDPOINT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(validRequest(vehicle.getVehicleId(), futureDeparture()))))
                .andExpect(status().isUnauthorized());

        assertThat(tripRepository.count()).isZero();
    }

    @ParameterizedTest(name = "statut : {0}, lecteur conducteur : {1}")
    @MethodSource("allowedTripReads")
    @DisplayName("Un trajet publié est consultable par tous les utilisateurs connectés, les autres par leur conducteur")
    void getTrip_WithAllowedUser_Returns200AndTrip(TripStatus tripStatus, boolean readerIsDriver) throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        AppUser reader = readerIsDriver ? driver : createVerifiedUser("lecteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        Trip trip = createTrip(driver, vehicle, tripStatus);
        String accessToken = accessTokenService.createAccessToken(reader.getUserId());

        var result = mockMvc.perform(get(TRIPS_ENDPOINT + "/" + trip.getTripId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + accessToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.tripId").value(trip.getTripId()))
                .andExpect(jsonPath("$.departureAddress").value("Place de la Mairie, 31170 Tournefeuille"))
                .andExpect(jsonPath("$.departureLat").value(43.5832))
                .andExpect(jsonPath("$.departureLng").value(1.3457))
                .andExpect(jsonPath("$.arrivalAddress").value("133B Avenue de Rangueil, 31400 Toulouse"))
                .andExpect(jsonPath("$.arrivalLat").value(43.5702))
                .andExpect(jsonPath("$.arrivalLng").value(1.4650))
                .andExpect(jsonPath("$.offeredSeats").value(3))
                .andExpect(jsonPath("$.availableSeats").value(3))
                .andExpect(jsonPath("$.distanceKm").value(12.15))
                .andExpect(jsonPath("$.durationMinutes").value(16))
                .andExpect(jsonPath("$.estimatedTotalCost").value(2.43))
                .andExpect(jsonPath("$.pricePerSeat").value(0.61))
                .andExpect(jsonPath("$.pricingRule").isNotEmpty())
                .andExpect(jsonPath("$.status").value(tripStatus.name()))
                .andExpect(jsonPath("$.driver.userId").value(driver.getUserId()))
                .andExpect(jsonPath("$.driver.firstName").value(driver.getFirstName()))
                .andExpect(jsonPath("$.vehicle.vehicleId").value(vehicle.getVehicleId()))
                .andExpect(jsonPath("$.vehicle.brand").value("Renault"))
                .andExpect(jsonPath("$.vehicle.model").value("Clio"))
                .andReturn();

        JsonNode response = objectMapper.readTree(result.getResponse().getContentAsString());
        assertThat(Instant.parse(response.get("departureDatetime").asString())).isEqualTo(trip.getDepartureDatetime());
    }

    @ParameterizedTest(name = "{0}")
    @EnumSource(value = TripStatus.class, names = {"CANCELLED", "COMPLETED"})
    @DisplayName("Un trajet annulé ou terminé est masqué aux autres utilisateurs")
    void getTrip_WithOtherUserAndUnpublishedTrip_Returns404(TripStatus tripStatus) throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        AppUser reader = createVerifiedUser("lecteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        Trip trip = createTrip(driver, vehicle, tripStatus);
        String accessToken = accessTokenService.createAccessToken(reader.getUserId());

        mockMvc.perform(get(TRIPS_ENDPOINT + "/" + trip.getTripId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + accessToken))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("TRIP_NOT_FOUND"));
    }

    @Test
    @DisplayName("Un identifiant de trajet inexistant renvoie une erreur 404")
    void getTrip_WithMissingTrip_Returns404() throws Exception {
        AppUser reader = createVerifiedUser("lecteur@univ-tlse3.fr");
        String accessToken = accessTokenService.createAccessToken(reader.getUserId());

        mockMvc.perform(get(TRIPS_ENDPOINT + "/" + Long.MAX_VALUE)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + accessToken))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("TRIP_NOT_FOUND"));
    }

    @Test
    @DisplayName("Même un trajet publié exige une authentification pour être consulté")
    void getTrip_WithoutToken_Returns401() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        Trip trip = createTrip(driver, vehicle, TripStatus.PUBLISHED);

        mockMvc.perform(get(TRIPS_ENDPOINT + "/" + trip.getTripId()))
                .andExpect(status().isUnauthorized());
    }

    @Test
    @DisplayName("La liste des trajets du conducteur inclut tous ses statuts, exclut les autres conducteurs et trie par date décroissante")
    void getMyTrips_WithMixedTrips_ReturnsOnlyCurrentDriverTripsSortedByDepartureDesc() throws Exception {
        AppUser otherDriver = createVerifiedUser("autre@univ-tlse3.fr");
        Vehicle otherVehicle = createVehicle(otherDriver, true);
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);

        Instant oldestDeparture = Instant.now().minus(1, ChronoUnit.DAYS).truncatedTo(ChronoUnit.SECONDS);
        Instant middleDeparture = futureDeparture();
        Instant latestDeparture = futureDeparture().plus(3, ChronoUnit.DAYS);

        Trip middleTrip = createTrip(driver, vehicle, TripStatus.CANCELLED, middleDeparture);
        createTrip(otherDriver, otherVehicle, TripStatus.PUBLISHED, latestDeparture.plus(1, ChronoUnit.DAYS));
        Trip latestTrip = createTrip(driver, vehicle, TripStatus.PUBLISHED, latestDeparture);
        Trip oldestTrip = createTrip(driver, vehicle, TripStatus.COMPLETED, oldestDeparture);

        String accessToken = accessTokenService.createAccessToken(driver.getUserId());

        var result = mockMvc.perform(get(MY_TRIPS_ENDPOINT)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + accessToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$").isArray())
                .andExpect(jsonPath("$.length()").value(3))
                .andExpect(jsonPath("$[0].tripId").value(latestTrip.getTripId()))
                .andExpect(jsonPath("$[0].status").value("PUBLISHED"))
                .andExpect(jsonPath("$[0].vehicle.vehicleId").value(vehicle.getVehicleId()))
                .andExpect(jsonPath("$[1].tripId").value(middleTrip.getTripId()))
                .andExpect(jsonPath("$[1].status").value("CANCELLED"))
                .andExpect(jsonPath("$[2].tripId").value(oldestTrip.getTripId()))
                .andExpect(jsonPath("$[2].status").value("COMPLETED"))
                .andReturn();

        JsonNode response = objectMapper.readTree(result.getResponse().getContentAsString());
        assertThat(Instant.parse(response.get(0).get("departureDatetime").asString())).isEqualTo(latestDeparture);
        assertThat(Instant.parse(response.get(1).get("departureDatetime").asString())).isEqualTo(middleDeparture);
        assertThat(Instant.parse(response.get(2).get("departureDatetime").asString())).isEqualTo(oldestDeparture);
        assertPublicDriver(response.get(0).get("driver"), driver);
    }

    @Test
    @DisplayName("Un conducteur sans trajet reçoit une liste vide")
    void getMyTrips_WithoutTrips_Returns200AndEmptyList() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        AppUser otherDriver = createVerifiedUser("autre@univ-tlse3.fr");
        Vehicle otherVehicle = createVehicle(otherDriver, true);
        createTrip(otherDriver, otherVehicle, TripStatus.PUBLISHED);

        String accessToken = accessTokenService.createAccessToken(driver.getUserId());

        mockMvc.perform(get(MY_TRIPS_ENDPOINT)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + accessToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$").isArray())
                .andExpect(jsonPath("$").isEmpty());
    }

    @Test
    @DisplayName("La liste des trajets du conducteur exige une authentification")
    void getMyTrips_WithoutToken_Returns401() throws Exception {
        mockMvc.perform(get(MY_TRIPS_ENDPOINT))
                .andExpect(status().isUnauthorized());
    }

    @Test
    @DisplayName("L'estimation renvoie la distance, la durée et les frais sans rien enregistrer en base")
    void estimateTrip_WithValidRequest_Returns200WithoutPersisting() throws Exception {
        AppUser user = createVerifiedUser("conducteur@univ-tlse3.fr");

        var result = sendEstimateRequest(user, validEstimateRequest())
                .andExpect(status().isOk())
                .andReturn();

        JsonNode response = objectMapper.readTree(result.getResponse().getContentAsString());
        assertThat(response.get("distanceKm").decimalValue()).isPositive();
        assertThat(response.get("durationMinutes").asInt()).isPositive();
        assertThat(response.get("estimatedTotalCost").decimalValue()).isPositive();
        assertThat(response.get("pricePerSeat").decimalValue()).isGreaterThanOrEqualTo(new BigDecimal("0.50"));
        assertThat(response.get("pricingRule").asString()).isEqualTo(TripPricingService.PRICING_RULE);
        assertThat(tripRepository.count()).isZero();
    }

    @Test
    @DisplayName("L'estimation produit les mêmes valeurs de routage et de tarif que la publication")
    void estimateTrip_MatchesCreateTripPricingAndRouting() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);

        var estimateResult = sendEstimateRequest(driver, validEstimateRequest())
                .andExpect(status().isOk())
                .andReturn();
        JsonNode estimate = objectMapper.readTree(estimateResult.getResponse().getContentAsString());

        var createResult = sendRequest(driver, validRequest(vehicle.getVehicleId(), futureDeparture()))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode created = objectMapper.readTree(createResult.getResponse().getContentAsString());

        assertThat(estimate.get("distanceKm").decimalValue())
                .isEqualByComparingTo(created.get("distanceKm").decimalValue());
        assertThat(estimate.get("durationMinutes").asInt())
                .isEqualTo(created.get("durationMinutes").asInt());
        assertThat(estimate.get("estimatedTotalCost").decimalValue())
                .isEqualByComparingTo(created.get("estimatedTotalCost").decimalValue());
        assertThat(estimate.get("pricePerSeat").decimalValue())
                .isEqualByComparingTo(created.get("pricePerSeat").decimalValue());
        assertThat(estimate.get("pricingRule").asString())
                .isEqualTo(created.get("pricingRule").asString());
    }

    @Test
    @DisplayName("L'estimation applique le plancher minimal de 0,50 € sur un trajet court")
    void estimateTrip_WithShortTrip_AppliesMinimumSeatPrice() throws Exception {
        AppUser user = createVerifiedUser("conducteur@univ-tlse3.fr");
        ObjectNode request = validEstimateRequest();
        // ~1 km à vol d'oiseau -> frais totaux < 0,50 € -> plancher appliqué
        request.put("arrivalLat", 43.5920);
        request.put("arrivalLng", 1.3457);

        var result = sendEstimateRequest(user, request)
                .andExpect(status().isOk())
                .andReturn();

        JsonNode response = objectMapper.readTree(result.getResponse().getContentAsString());
        assertThat(response.get("pricePerSeat").decimalValue()).isEqualByComparingTo("0.50");
    }

    @ParameterizedTest(name = "{0} = {1}")
    @MethodSource("invalidEstimateRequests")
    @DisplayName("Les contraintes du DTO d'estimation sont appliquées")
    void estimateTrip_WithInvalidRequest_Returns400(
            String field, String invalidJsonValue, String expectedCode) throws Exception {
        AppUser user = createVerifiedUser("conducteur@univ-tlse3.fr");
        ObjectNode request = validEstimateRequest();
        request.set(field, objectMapper.readTree(invalidJsonValue));

        var response = sendEstimateRequest(user, request)
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value(expectedCode));

        if ("VALIDATION_ERROR".equals(expectedCode)) {
            response.andExpect(jsonPath("$.fieldErrors." + field).isNotEmpty());
        }
    }

    @Test
    @DisplayName("Un départ et une arrivée identiques sont refusés à l'estimation")
    void estimateTrip_WithSameLocations_Returns400() throws Exception {
        AppUser user = createVerifiedUser("conducteur@univ-tlse3.fr");
        ObjectNode request = validEstimateRequest();
        request.put("arrivalLat", 43.5832);
        request.put("arrivalLng", 1.3457);

        sendEstimateRequest(user, request)
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
    }

    @Test
    @DisplayName("L'estimation exige une authentification")
    void estimateTrip_WithoutToken_Returns401() throws Exception {
        mockMvc.perform(post(ESTIMATE_TRIP_ENDPOINT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(validEstimateRequest())))
                .andExpect(status().isUnauthorized());
    }

    private Trip createTrip(AppUser driver, Vehicle vehicle, TripStatus status) {
        return createTrip(driver, vehicle, status, futureDeparture());
    }

    private Trip createTrip(AppUser driver, Vehicle vehicle, TripStatus status, Instant departureDatetime) {
        return tripRepository.saveAndFlush(Trip.builder()
                .departureAddress("Place de la Mairie, 31170 Tournefeuille")
                .departureLat(43.5832)
                .departureLng(1.3457)
                .arrivalAddress("133B Avenue de Rangueil, 31400 Toulouse")
                .arrivalLat(43.5702)
                .arrivalLng(1.4650)
                .departureDatetime(departureDatetime)
                .offeredSeats(3)
                .availableSeats(3)
                .distanceKm(new BigDecimal("12.15"))
                .durationMinutes(16)
                .estimatedTotalCost(new BigDecimal("2.43"))
                .pricePerSeat(new BigDecimal("0.61"))
                .status(status)
                .driver(driver)
                .vehicle(vehicle)
                .build());
    }

    private void assertPublicDriver(JsonNode response, AppUser driver) {
        assertThat(response.propertyNames()).containsExactlyInAnyOrder(
                "userId", "firstName", "lastName", "photoUrl", "bio", "createdAt");
        assertThat(response.get("userId").asLong()).isEqualTo(driver.getUserId());
        assertThat(response.get("firstName").asString()).isEqualTo(driver.getFirstName());
        assertThat(response.get("lastName").asString()).isEqualTo(driver.getLastName());
        assertThat(response.get("photoUrl").asString()).isEqualTo("https://api.example.test/photos/profil.jpg");
        assertThat(response.get("bio").asString()).isEqualTo(driver.getBio());
        // Relire la valeur persistée : la base peut arrondir la précision de @PrePersist.
        Instant createdAt = userRepository.findById(driver.getUserId()).orElseThrow().getCreatedAt();
        assertThat(Instant.parse(response.get("createdAt").asString())).isEqualTo(createdAt);
    }

    private void assertPersistedTrip(long tripId, AppUser driver, Vehicle vehicle, Instant departure,
                                     int offeredSeats, String departureAddress, String arrivalAddress) {
        // Les relations LAZY nécessitent une transaction pour être consultées.
        // Elle démarre après la requête pour vérifier les données enregistrées
        // sans englober l'appel du service dans la transaction du test.
        TransactionTemplate readTransaction = new TransactionTemplate(transactionManager);
        readTransaction.setReadOnly(true);
        readTransaction.executeWithoutResult(transaction -> {
            Trip saved = tripRepository.findById(tripId).orElseThrow();
            assertThat(saved.getDepartureAddress()).isEqualTo(departureAddress);
            assertThat(saved.getDepartureLat()).isEqualTo(43.5832);
            assertThat(saved.getDepartureLng()).isEqualTo(1.3457);
            assertThat(saved.getArrivalAddress()).isEqualTo(arrivalAddress);
            assertThat(saved.getArrivalLat()).isEqualTo(43.5702);
            assertThat(saved.getArrivalLng()).isEqualTo(1.4650);
            assertThat(saved.getDepartureDatetime()).isEqualTo(departure);
            assertThat(saved.getOfferedSeats()).isEqualTo(offeredSeats);
            assertThat(saved.getAvailableSeats()).isEqualTo(offeredSeats);
            assertThat(saved.getDistanceKm()).isPositive();
            assertThat(saved.getDurationMinutes()).isPositive();
            assertThat(saved.getEstimatedTotalCost()).isPositive();
            assertThat(saved.getPricePerSeat()).isGreaterThanOrEqualTo(new BigDecimal("0.50"));
            assertThat(saved.getVersion()).isEqualTo(0L);
            assertThat(saved.getStatus()).isEqualTo(TripStatus.PUBLISHED);
            assertThat(saved.getDriver().getUserId()).isEqualTo(driver.getUserId());
            assertThat(saved.getDriver().getEmail()).isEqualTo(driver.getEmail());
            assertThat(saved.getVehicle().getVehicleId()).isEqualTo(vehicle.getVehicleId());
            assertThat(saved.getVehicle().getModel()).isEqualTo(vehicle.getModel());
        });
    }

    private ResultActions sendRequest(AppUser driver, ObjectNode request) throws Exception {
        return mockMvc.perform(post(TRIPS_ENDPOINT)
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + accessTokenService.createAccessToken(driver.getUserId()))
                .contentType(MediaType.APPLICATION_JSON)
                .content(objectMapper.writeValueAsString(request)));
    }

    private ResultActions sendEstimateRequest(AppUser user, ObjectNode request) throws Exception {
        return mockMvc.perform(post(ESTIMATE_TRIP_ENDPOINT)
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + accessTokenService.createAccessToken(user.getUserId()))
                .contentType(MediaType.APPLICATION_JSON)
                .content(objectMapper.writeValueAsString(request)));
    }

    private ObjectNode validEstimateRequest() {
        return objectMapper.createObjectNode()
                .put("departureLat", 43.5832)
                .put("departureLng", 1.3457)
                .put("arrivalLat", 43.5702)
                .put("arrivalLng", 1.4650)
                .put("offeredSeats", 3);
    }

    private ObjectNode validRequest(long vehicleId, Instant departure) {
        return objectMapper.createObjectNode()
                .put("vehicleId", vehicleId)
                .put("departureAddress", "  Place de la Mairie, 31170 Tournefeuille  ")
                .put("departureLat", 43.5832)
                .put("departureLng", 1.3457)
                .put("arrivalAddress", "  133B Avenue de Rangueil, 31400 Toulouse  ")
                .put("arrivalLat", 43.5702)
                .put("arrivalLng", 1.4650)
                .put("departureDatetime", departure.toString())
                .put("offeredSeats", 3);
    }

    private Instant futureDeparture() {
        // Une date fixe finirait par être passée ; deux jours laissent une marge d'exécution.
        // La précision à la seconde évite les écarts d'arrondi lors du stockage en base.
        return Instant.now().plus(2, ChronoUnit.DAYS).truncatedTo(ChronoUnit.SECONDS);
    }

    private Vehicle createVehicle(AppUser owner, boolean active) {
        return vehicleRepository.saveAndFlush(Vehicle.builder()
                .user(owner)
                .brand("Renault")
                .model("Clio")
                .passengerCapacity(4)
                .active(active)
                .build());
    }

    private AppUser createVerifiedUser(String email) {
        return userRepository.saveAndFlush(AppUser.builder()
                .email(email)
                .passwordHash("hash-prive-reserve-au-test")
                .emailVerified(true)
                .termsAccepted(true)
                .firstName("Camille")
                .lastName("Martin")
                .photoFileName("profil.jpg")
                .bio("Conducteur entre Tournefeuille et l'IUT Rangueil")
                .verificationCode("123456")
                .verificationCodeExpiresAt(futureDeparture())
                .build());
    }

    private enum UnavailableVehicle {
        MISSING,
        INACTIVE,
        OTHER_OWNER
    }
}
