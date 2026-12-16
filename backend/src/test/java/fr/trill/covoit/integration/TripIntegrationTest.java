package fr.trill.covoit.integration;

import fr.trill.covoit.model.AppUser;
import fr.trill.covoit.model.Trip;
import fr.trill.covoit.model.Vehicle;
import fr.trill.covoit.model.enums.TripStatus;
import fr.trill.covoit.repository.AppUserRepository;
import fr.trill.covoit.repository.TripRepository;
import fr.trill.covoit.repository.VehicleRepository;
import fr.trill.covoit.service.AccessTokenService;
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
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.temporal.ChronoUnit;
import java.util.LinkedHashMap;
import java.util.Map;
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
    private static final ZoneId PARIS_ZONE = ZoneId.of("Europe/Paris");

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

    private static Stream<Arguments> allowedTripReads() {
        return Stream.of(
                Arguments.of(TripStatus.PUBLISHED, true),
                Arguments.of(TripStatus.PUBLISHED, false),
                Arguments.of(TripStatus.CANCELLED, true),
                Arguments.of(TripStatus.COMPLETED, true)
        );
    }

    private static Stream<Arguments> invalidSearchParams() {
        return Stream.of(
                Arguments.of("departureLat", null),
                Arguments.of("departureLat", "-91.0"),
                Arguments.of("departureLat", "91.0"),
                Arguments.of("departureLat", "abc"),
                Arguments.of("departureLng", null),
                Arguments.of("departureLng", "-181.0"),
                Arguments.of("departureLng", "181.0"),
                Arguments.of("arrivalLat", null),
                Arguments.of("arrivalLat", "95.0"),
                Arguments.of("arrivalLng", null),
                Arguments.of("arrivalLng", "185.0"),
                Arguments.of("date", null),
                Arguments.of("date", "demain"),
                Arguments.of("departureTime", "25:00"),
                Arguments.of("timeMarginMinutes", "-1"),
                Arguments.of("timeMarginMinutes", "721"),
                Arguments.of("radiusKm", "0.4"),
                Arguments.of("radiusKm", "50.1"),
                Arguments.of("maxPrice", "-0.01"),
                Arguments.of("minSeats", "0"),
                Arguments.of("minSeats", "deux")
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
    @DisplayName("La recherche filtre par proximité géographique et date, puis trie par heure de départ croissante")
    void searchTrips_WithMatchingDateAndProximity_ReturnsTripsSortedByDepartureAsc() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        AppUser passenger = createVerifiedUser("passager@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        LocalDate searchDate = futureParisDate(3);

        // ~1 km du point de départ recherché (dans le rayon adaptatif de 2 km)
        Trip laterTrip = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 14, 0), 43.5922, 1.3457, 43.5702, 1.4650, 3, new BigDecimal("2.50"));
        Trip earlierTrip = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 8, 30), 43.5832, 1.3457, 43.5702, 1.4650, 2, new BigDecimal("1.80"));
        // ~3 km du point de départ recherché (hors du rayon adaptatif de 2 km pour un trajet < 15 km)
        createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 10, 0), 43.6102, 1.3457, 43.5702, 1.4650, 3, new BigDecimal("1.50"));
        // Bon itinéraire mais le lendemain
        createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate.plusDays(1), 8, 30), 43.5832, 1.3457, 43.5702, 1.4650, 3, new BigDecimal("1.50"));

        var result = performSearch(passenger, defaultSearchParams(searchDate))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$").isArray())
                .andExpect(jsonPath("$.length()").value(2))
                .andExpect(jsonPath("$[0].tripId").value(earlierTrip.getTripId()))
                .andExpect(jsonPath("$[1].tripId").value(laterTrip.getTripId()))
                .andExpect(jsonPath("$[0].vehicle.vehicleId").value(vehicle.getVehicleId()))
                .andReturn();

        JsonNode response = objectMapper.readTree(result.getResponse().getContentAsString());
        assertPublicDriver(response.get(0).get("driver"), driver);
    }

    @Test
    @DisplayName("La recherche applique un rayon adaptatif de 5 km sur trajet long et accepte un rayon personnalisé")
    void searchTrips_WithLongTripAdaptiveRadiusAndOverride_RespectsRadius() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        AppUser passenger = createVerifiedUser("passager@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        LocalDate searchDate = futureParisDate(3);

        // Toulouse (43.6047, 1.4442) -> Montauban (44.0176, 1.3549) (~46,5 km >= 15 km -> rayon défaut 5 km)
        // ~3,5 km au nord du départ -> inclus par défaut
        Trip within5Km = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 9, 0), 43.6362, 1.4442, 44.0176, 1.3549, 3, new BigDecimal("4.00"));
        // ~6 km au nord du départ -> exclu par défaut, inclus avec radiusKm=8
        Trip within8Km = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 10, 0), 43.6587, 1.4442, 44.0176, 1.3549, 3, new BigDecimal("4.00"));

        Map<String, String> longTripParams = new LinkedHashMap<>();
        longTripParams.put("departureLat", "43.6047");
        longTripParams.put("departureLng", "1.4442");
        longTripParams.put("arrivalLat", "44.0176");
        longTripParams.put("arrivalLng", "1.3549");
        longTripParams.put("date", searchDate.toString());

        performSearch(passenger, longTripParams)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].tripId").value(within5Km.getTripId()));

        longTripParams.put("radiusKm", "8.0");
        performSearch(passenger, longTripParams)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(2))
                .andExpect(jsonPath("$[0].tripId").value(within5Km.getTripId()))
                .andExpect(jsonPath("$[1].tripId").value(within8Km.getTripId()));
    }

    @Test
    @DisplayName("La recherche applique l'heure et la marge horaire (par défaut 60 min ou personnalisée) et ignore la marge sans heure")
    void searchTrips_WithDepartureTimeAndMargin_FiltersTimeWindow() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        AppUser passenger = createVerifiedUser("passager@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        LocalDate searchDate = futureParisDate(3);

        createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 6, 59), 43.5832, 1.3457, 43.5702, 1.4650, 3, new BigDecimal("2.00"));
        Trip lowerBound = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 7, 0), 43.5832, 1.3457, 43.5702, 1.4650, 3, new BigDecimal("2.00"));
        Trip exactMatch = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 8, 0), 43.5832, 1.3457, 43.5702, 1.4650, 3, new BigDecimal("2.00"));
        Trip upperBound = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 9, 0), 43.5832, 1.3457, 43.5702, 1.4650, 3, new BigDecimal("2.00"));
        createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 9, 1), 43.5832, 1.3457, 43.5702, 1.4650, 3, new BigDecimal("2.00"));

        // Heure sans marge -> ±60 min par défaut (07:00 à 09:00 inclus)
        Map<String, String> defaultMarginParams = defaultSearchParams(searchDate);
        defaultMarginParams.put("departureTime", "08:00");
        performSearch(passenger, defaultMarginParams)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(3))
                .andExpect(jsonPath("$[0].tripId").value(lowerBound.getTripId()))
                .andExpect(jsonPath("$[1].tripId").value(exactMatch.getTripId()))
                .andExpect(jsonPath("$[2].tripId").value(upperBound.getTripId()));

        // Marge personnalisée de 15 min -> seul 08:00 correspond
        Map<String, String> customMarginParams = defaultSearchParams(searchDate);
        customMarginParams.put("departureTime", "08:00");
        customMarginParams.put("timeMarginMinutes", "15");
        performSearch(passenger, customMarginParams)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].tripId").value(exactMatch.getTripId()));

        // Sans departureTime -> timeMarginMinutes est ignoré (les 5 trajets de la journée remontent)
        Map<String, String> ignoredMarginParams = defaultSearchParams(searchDate);
        ignoredMarginParams.put("timeMarginMinutes", "15");
        performSearch(passenger, ignoredMarginParams)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(5));
    }

    @Test
    @DisplayName("Les filtres maxPrice et minSeats fonctionnent seuls et combinés avec la fenêtre horaire")
    void searchTrips_WithMaxPriceMinSeatsAndCombinedFilters_RespectsAllLimits() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        AppUser passenger = createVerifiedUser("passager@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        LocalDate searchDate = futureParisDate(3);

        Trip cheapOneSeat = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 8, 0), 43.5832, 1.3457, 43.5702, 1.4650, 1, new BigDecimal("2.00"));
        Trip matchingAll = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 8, 15), 43.5832, 1.3457, 43.5702, 1.4650, 2, new BigDecimal("4.50"));
        Trip expensiveManySeats = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 8, 20), 43.5832, 1.3457, 43.5702, 1.4650, 3, new BigDecimal("6.00"));
        Trip laterMatchingPriceAndSeats = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 11, 0), 43.5832, 1.3457, 43.5702, 1.4650, 3, new BigDecimal("3.00"));

        // maxPrice seul (borne exacte 4.50 incluse)
        Map<String, String> priceOnly = defaultSearchParams(searchDate);
        priceOnly.put("maxPrice", "4.50");
        performSearch(passenger, priceOnly)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(3))
                .andExpect(jsonPath("$[0].tripId").value(cheapOneSeat.getTripId()))
                .andExpect(jsonPath("$[1].tripId").value(matchingAll.getTripId()))
                .andExpect(jsonPath("$[2].tripId").value(laterMatchingPriceAndSeats.getTripId()));

        // minSeats seul
        Map<String, String> seatsOnly = defaultSearchParams(searchDate);
        seatsOnly.put("minSeats", "2");
        performSearch(passenger, seatsOnly)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(3))
                .andExpect(jsonPath("$[0].tripId").value(matchingAll.getTripId()))
                .andExpect(jsonPath("$[1].tripId").value(expensiveManySeats.getTripId()))
                .andExpect(jsonPath("$[2].tripId").value(laterMatchingPriceAndSeats.getTripId()));

        // Filtres combinés : prix + places + fenêtre horaire
        Map<String, String> combined = defaultSearchParams(searchDate);
        combined.put("departureTime", "08:00");
        combined.put("timeMarginMinutes", "30");
        combined.put("maxPrice", "4.50");
        combined.put("minSeats", "2");
        performSearch(passenger, combined)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].tripId").value(matchingAll.getTripId()));
    }

    @Test
    @DisplayName("La recherche exclut les trajets passés, annulés, terminés ou complets et conserve les trajets du conducteur connecté")
    void searchTrips_ExcludesPastCancelledCompletedAndFullTrips_AndKeepsOwnTrip() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        LocalDate futureDate = futureParisDate(3);
        LocalDate pastDate = LocalDate.now(PARIS_ZONE).minusDays(2);

        // Trajet passé
        createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(pastDate, 10, 0), 43.5832, 1.3457, 43.5702, 1.4650, 3, new BigDecimal("2.00"));
        // Trajet annulé
        createCustomTrip(driver, vehicle, TripStatus.CANCELLED,
                parisInstant(futureDate, 9, 0), 43.5832, 1.3457, 43.5702, 1.4650, 3, new BigDecimal("2.00"));
        // Trajet terminé
        createCustomTrip(driver, vehicle, TripStatus.COMPLETED,
                parisInstant(futureDate, 10, 0), 43.5832, 1.3457, 43.5702, 1.4650, 3, new BigDecimal("2.00"));
        // Trajet complet (0 place disponible)
        createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(futureDate, 11, 0), 43.5832, 1.3457, 43.5702, 1.4650, 0, new BigDecimal("2.00"));
        // Propre trajet publié du conducteur connecté -> doit rester visible
        Trip ownPublishedTrip = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(futureDate, 12, 0), 43.5832, 1.3457, 43.5702, 1.4650, 1, new BigDecimal("2.00"));

        performSearch(driver, defaultSearchParams(futureDate))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].tripId").value(ownPublishedTrip.getTripId()));

        performSearch(driver, defaultSearchParams(pastDate))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$").isArray())
                .andExpect(jsonPath("$").isEmpty());
    }

    @Test
    @DisplayName("Un trajet passé le jour même n'est jamais retourné")
    void searchTrips_ExcludesSameDayPastTrip() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver, true);
        Instant twoMinutesAgo = Instant.now().minus(2, ChronoUnit.MINUTES).truncatedTo(ChronoUnit.SECONDS);
        LocalDate sameDayParis = twoMinutesAgo.atZone(PARIS_ZONE).toLocalDate();

        createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                twoMinutesAgo, 43.5832, 1.3457, 43.5702, 1.4650, 2, new BigDecimal("2.00"));

        performSearch(driver, defaultSearchParams(sameDayParis))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$").isArray())
                .andExpect(jsonPath("$").isEmpty());
    }

    @Test
    @DisplayName("Une recherche sans résultat renvoie 200 avec une liste vide")
    void searchTrips_WhenNoTripMatches_Returns200AndEmptyList() throws Exception {
        AppUser passenger = createVerifiedUser("passager@univ-tlse3.fr");

        performSearch(passenger, defaultSearchParams(futureParisDate(5)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$").isArray())
                .andExpect(jsonPath("$").isEmpty());
    }

    @ParameterizedTest(name = "{0} = {1}")
    @MethodSource("invalidSearchParams")
    @DisplayName("Les paramètres de recherche invalides ou manquants renvoient 400 VALIDATION_ERROR")
    void searchTrips_WithInvalidQueryParams_Returns400ValidationError(String paramName, String invalidValue)
            throws Exception {
        AppUser passenger = createVerifiedUser("passager@univ-tlse3.fr");
        Map<String, String> params = defaultSearchParams(futureParisDate(3));
        if (invalidValue == null) {
            params.remove(paramName);
        } else {
            params.put(paramName, invalidValue);
        }

        performSearch(passenger, params)
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"))
                .andExpect(jsonPath("$.fieldErrors." + paramName).isNotEmpty());
    }

    @Test
    @DisplayName("La recherche de trajets exige une authentification")
    void searchTrips_WithoutToken_Returns401() throws Exception {
        mockMvc.perform(get(TRIPS_ENDPOINT)
                        .param("departureLat", "43.5832")
                        .param("departureLng", "1.3457")
                        .param("arrivalLat", "43.5702")
                        .param("arrivalLng", "1.4650")
                        .param("date", futureParisDate(3).toString()))
                .andExpect(status().isUnauthorized());
    }

    private ResultActions performSearch(AppUser user, Map<String, String> queryParams) throws Exception {
        var requestBuilder = get(TRIPS_ENDPOINT)
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + accessTokenService.createAccessToken(user.getUserId()));
        queryParams.forEach(requestBuilder::param);
        return mockMvc.perform(requestBuilder);
    }

    private Map<String, String> defaultSearchParams(LocalDate date) {
        Map<String, String> params = new LinkedHashMap<>();
        params.put("departureLat", "43.5832");
        params.put("departureLng", "1.3457");
        params.put("arrivalLat", "43.5702");
        params.put("arrivalLng", "1.4650");
        params.put("date", date.toString());
        return params;
    }

    private LocalDate futureParisDate(int daysAhead) {
        return LocalDate.now(PARIS_ZONE).plusDays(daysAhead);
    }

    private Instant parisInstant(LocalDate date, int hour, int minute) {
        return ZonedDateTime.of(date, LocalTime.of(hour, minute), PARIS_ZONE).toInstant();
    }

    private Trip createCustomTrip(AppUser driver, Vehicle vehicle, TripStatus status, Instant departureDatetime,
                                  double departureLat, double departureLng, double arrivalLat, double arrivalLng,
                                  int availableSeats, BigDecimal pricePerSeat) {
        int offeredSeats = Math.max(3, availableSeats);
        return tripRepository.saveAndFlush(Trip.builder()
                .departureAddress("Départ test")
                .departureLat(departureLat)
                .departureLng(departureLng)
                .arrivalAddress("Arrivée test")
                .arrivalLat(arrivalLat)
                .arrivalLng(arrivalLng)
                .departureDatetime(departureDatetime)
                .offeredSeats(offeredSeats)
                .availableSeats(availableSeats)
                .distanceKm(new BigDecimal("12.15"))
                .durationMinutes(16)
                .estimatedTotalCost(new BigDecimal("2.43"))
                .pricePerSeat(pricePerSeat)
                .status(status)
                .driver(driver)
                .vehicle(vehicle)
                .build());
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
