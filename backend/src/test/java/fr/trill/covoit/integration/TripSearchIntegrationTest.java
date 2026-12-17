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
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpHeaders;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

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
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest(properties = {
        "spring.datasource.url=jdbc:h2:mem:trip-search-testdb;DB_CLOSE_DELAY=-1;MODE=PostgreSQL"
})
@AutoConfigureMockMvc
class TripSearchIntegrationTest {

    private static final String TRIPS_ENDPOINT = "/trips";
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

    @Test
    @DisplayName("La recherche filtre par proximité géographique (départ) et date, puis trie par heure de départ croissante")
    void searchTrips_WithMatchingDateAndDepartureProximity_ReturnsTripsSortedByDepartureAsc() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        AppUser passenger = createVerifiedUser("passager@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver);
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
    @DisplayName("La recherche filtre également la proximité sur l'arrivée (inclut dans le rayon, exclut hors rayon)")
    void searchTrips_WithArrivalProximity_IncludesNearbyArrivalAndExcludesDistantArrival() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        AppUser passenger = createVerifiedUser("passager@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver);
        LocalDate searchDate = futureParisDate(3);

        // Bon départ, arrivée à ~1 km de l'arrivée recherchée -> inclus dans le rayon adaptatif de 2 km
        Trip nearbyArrivalTrip = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 9, 0), 43.5832, 1.3457, 43.5792, 1.4650, 3, new BigDecimal("2.00"));
        // Bon départ, arrivée à ~3 km de l'arrivée recherchée -> exclu par défaut, inclus si radiusKm=4
        Trip distantArrivalTrip = createCustomTrip(driver, vehicle, TripStatus.PUBLISHED,
                parisInstant(searchDate, 10, 0), 43.5832, 1.3457, 43.5972, 1.4650, 3, new BigDecimal("2.00"));

        Map<String, String> params = defaultSearchParams(searchDate);
        performSearch(passenger, params)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].tripId").value(nearbyArrivalTrip.getTripId()));

        params.put("radiusKm", "4.0");
        performSearch(passenger, params)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(2))
                .andExpect(jsonPath("$[0].tripId").value(nearbyArrivalTrip.getTripId()))
                .andExpect(jsonPath("$[1].tripId").value(distantArrivalTrip.getTripId()));
    }

    @Test
    @DisplayName("La recherche applique un rayon adaptatif de 5 km sur trajet long et accepte un rayon personnalisé")
    void searchTrips_WithLongTripAdaptiveRadiusAndOverride_RespectsRadius() throws Exception {
        AppUser driver = createVerifiedUser("conducteur@univ-tlse3.fr");
        AppUser passenger = createVerifiedUser("passager@univ-tlse3.fr");
        Vehicle vehicle = createVehicle(driver);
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
        Vehicle vehicle = createVehicle(driver);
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
        Vehicle vehicle = createVehicle(driver);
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
        Vehicle vehicle = createVehicle(driver);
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
        Vehicle vehicle = createVehicle(driver);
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

    private void assertPublicDriver(JsonNode response, AppUser driver) {
        assertThat(response.propertyNames()).containsExactlyInAnyOrder(
                "userId", "firstName", "lastName", "photoUrl", "bio", "createdAt");
        assertThat(response.get("userId").asLong()).isEqualTo(driver.getUserId());
        assertThat(response.get("firstName").asString()).isEqualTo(driver.getFirstName());
        assertThat(response.get("lastName").asString()).isEqualTo(driver.getLastName());
        assertThat(response.get("photoUrl").asString()).isEqualTo("https://api.example.test/photos/profil.jpg");
        assertThat(response.get("bio").asString()).isEqualTo(driver.getBio());
        Instant createdAt = userRepository.findById(driver.getUserId()).orElseThrow().getCreatedAt();
        assertThat(Instant.parse(response.get("createdAt").asString())).isEqualTo(createdAt);
    }

    private Vehicle createVehicle(AppUser owner) {
        return vehicleRepository.saveAndFlush(Vehicle.builder()
                .user(owner)
                .brand("Renault")
                .model("Clio")
                .passengerCapacity(4)
                .active(true)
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
                .verificationCodeExpiresAt(Instant.now().plus(2, ChronoUnit.DAYS).truncatedTo(ChronoUnit.SECONDS))
                .build());
    }
}
