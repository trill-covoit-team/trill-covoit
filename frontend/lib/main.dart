import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/constants/api_constants.dart';
import 'package:trill_covoit/core/location/geocoding_service.dart';
import 'package:trill_covoit/core/navigation/main_shell.dart';
import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/core/theme/app_theme.dart';
import 'package:trill_covoit/features/auth/auth_api_service.dart';
import 'package:trill_covoit/features/auth/auth_provider.dart';
import 'package:trill_covoit/features/auth/auth_session.dart';
import 'package:trill_covoit/features/auth/landing_screen.dart';
import 'package:trill_covoit/features/auth/login_screen.dart';
import 'package:trill_covoit/features/auth/register_screen.dart';
import 'package:trill_covoit/features/trips/trip_api_service.dart';
import 'package:trill_covoit/features/trips/trip_provider.dart';
import 'package:trill_covoit/features/user/user_api_service.dart';
import 'package:trill_covoit/features/user/user_provider.dart';
import 'package:trill_covoit/features/vehicles/vehicle_api_service.dart';
import 'package:trill_covoit/features/vehicles/vehicle_provider.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatefulWidget {
  const MainApp({super.key, this.authProvider, this.apiClientBuilder, this.geocodingService});

  final AuthProvider? authProvider;
  final ApiClient Function(TokenProvider tokenProvider)? apiClientBuilder;
  final GeocodingService? geocodingService;

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  http.Client? _ownedHttpClient;
  GeocodingService? _ownedGeocodingService;

  @override
  void dispose() {
    _ownedHttpClient?.close();
    super.dispose();
  }

  ApiClient _createApiClient(TokenProvider tokenProvider) {
    if (widget.apiClientBuilder != null) {
      return widget.apiClientBuilder!(tokenProvider);
    }
    _ownedHttpClient ??= http.Client();
    return ApiClient(
      client: _ownedHttpClient!,
      baseUrl: ApiConstants.baseUrl,
      tokenProvider: tokenProvider,
    );
  }

  GeocodingService _getGeocodingService() {
    if (widget.geocodingService != null) {
      return widget.geocodingService!;
    }
    _ownedHttpClient ??= http.Client();
    return _ownedGeocodingService ??= GeocodingService(client: _ownedHttpClient!);
  }

  @override
  Widget build(BuildContext context) {
    final shell = _AppShell(
      apiClientBuilder: _createApiClient,
      geocodingServiceBuilder: _getGeocodingService,
    );

    if (widget.authProvider != null) {
      return ChangeNotifierProvider<AuthProvider>.value(value: widget.authProvider!, child: shell);
    }

    return ChangeNotifierProvider<AuthProvider>(
      create: (_) =>
          AuthProvider(apiService: AuthApiService(apiClient: _createApiClient(() => null))),
      child: shell,
    );
  }
}

class _AppShell extends StatelessWidget {
  const _AppShell({required this.apiClientBuilder, required this.geocodingServiceBuilder});

  final ApiClient Function(TokenProvider tokenProvider) apiClientBuilder;
  final GeocodingService Function() geocodingServiceBuilder;

  @override
  Widget build(BuildContext context) {
    final session = context.select<AuthProvider, AuthSession?>((auth) => auth.currentSession);

    if (session != null) {
      // MultiProvider est monté au-dessus de MaterialApp (et donc du Navigator)
      // pour que les routes poussées (EditProfileScreen, VehiclesScreen...) y accèdent.
      return _AuthenticatedShell(
        key: ValueKey(session.userId),
        apiClientBuilder: apiClientBuilder,
        geocodingServiceBuilder: geocodingServiceBuilder,
      );
    }

    return MaterialApp(
      title: 'TRILL Covoit’',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      debugShowCheckedModeBanner: false,
      home: Builder(
        builder: (navigatorContext) => LandingScreen(
          onStart: () => Navigator.of(
            navigatorContext,
          ).push(MaterialPageRoute<void>(builder: (_) => const RegisterScreen())),
          onLogin: () => Navigator.of(
            navigatorContext,
          ).push(MaterialPageRoute<void>(builder: (_) => const LoginScreen())),
        ),
      ),
    );
  }
}

class _AuthenticatedShell extends StatefulWidget {
  const _AuthenticatedShell({
    super.key,
    required this.apiClientBuilder,
    required this.geocodingServiceBuilder,
  });

  final ApiClient Function(TokenProvider tokenProvider) apiClientBuilder;
  final GeocodingService Function() geocodingServiceBuilder;

  @override
  State<_AuthenticatedShell> createState() => _AuthenticatedShellState();
}

class _AuthenticatedShellState extends State<_AuthenticatedShell> {
  late final ApiClient _apiClient;
  late final GeocodingService _geocodingService;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _apiClient = widget.apiClientBuilder(() => auth.accessToken);
    _geocodingService = widget.geocodingServiceBuilder();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<GeocodingService>.value(value: _geocodingService),
        ChangeNotifierProvider(
          create: (_) => UserProvider(apiService: UserApiService(apiClient: _apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => VehicleProvider(apiService: VehicleApiService(apiClient: _apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => TripProvider(apiService: TripApiService(apiClient: _apiClient)),
        ),
      ],
      child: MaterialApp(
        title: 'TRILL Covoit’',
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.system,
        debugShowCheckedModeBanner: false,
        home: MainShell(onLogout: () => context.read<AuthProvider>().logout()),
      ),
    );
  }
}
