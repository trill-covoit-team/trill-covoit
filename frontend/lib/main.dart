import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/constants/api_constants.dart';
import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/core/theme/app_theme.dart';
import 'package:trill_covoit/features/auth/auth_api_service.dart';
import 'package:trill_covoit/features/auth/auth_provider.dart';
import 'package:trill_covoit/features/auth/landing_screen.dart';
import 'package:trill_covoit/features/auth/register_screen.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key, this.authProvider});

  final AuthProvider? authProvider;

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp(
      title: 'TRILL Covoit’',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      debugShowCheckedModeBanner: false,
      home: Builder(
        builder: (navigatorContext) => LandingScreen(
          onStart: () => Navigator.of(navigatorContext).push(
            MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
          ),
        ),
      ),
    );

    if (authProvider != null) {
      return ChangeNotifierProvider<AuthProvider>.value(
        value: authProvider!,
        child: app,
      );
    }

    return ChangeNotifierProvider<AuthProvider>(
      create: (_) => AuthProvider(
        apiService: AuthApiService(
          apiClient: ApiClient(
            client: http.Client(),
            baseUrl: ApiConstants.baseUrl,
          ),
        ),
      ),
      child: app,
    );
  }
}
