import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'bloc/auth/auth_cubit.dart';
import 'providers/cart_provider.dart';
import 'providers/catalog_provider.dart';
import 'providers/store_operations_provider.dart';
import 'providers/theme_settings.dart';
import 'repositories/product_repository.dart';
import 'repositories/store_photo_repository.dart';
import 'screens/catalog_home_screen.dart';
import 'screens/login_screen.dart';

const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);
const _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final supabaseKey = _supabasePublishableKey.isNotEmpty
      ? _supabasePublishableKey
      : _supabaseAnonKey;
  if (_supabaseUrl.isEmpty || supabaseKey.isEmpty) {
    runApp(const SupabaseSetupRequiredApp());
    return;
  }
  await Supabase.initialize(
    url: _supabaseUrl,
    publishableKey: supabaseKey,
  );
  final prefs = await SharedPreferences.getInstance();
  final initialDarkMode = prefs.getBool('app_theme_dark_mode') ?? false;
  final supabase = Supabase.instance.client;

  runApp(
    MultiBlocProvider(
      providers: [BlocProvider<AuthCubit>(create: (_) => AuthCubit(supabase))],
      child: Provider<StorePhotoRepository>(
        create: (_) => StorePhotoRepository(supabase),
        child: ChangeNotifierProvider<ThemeSettings>(
          create: (_) => ThemeSettings(prefs, initialDarkMode),
          child: ChangeNotifierProvider(
            create: (_) => CartProvider(),
            child: ChangeNotifierProvider(
              create: (_) =>
                  CatalogProvider(repository: ProductRepository(supabase)),
              child: ChangeNotifierProvider(
                create: (_) => StoreOperationsProvider(prefs),
                child: IronFuelApp(
                  initialSignedIn: supabase.auth.currentSession != null,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class IronFuelApp extends StatelessWidget {
  const IronFuelApp({required this.initialSignedIn, super.key});

  final bool initialSignedIn;

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.watch<ThemeSettings>().isDarkMode;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Fuel Health',
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
        },
      ),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF9EFF00),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF9EFF00),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: initialSignedIn ? const CatalogHomeScreen() : const LoginScreen(),
    );
  }
}

class SupabaseSetupRequiredApp extends StatelessWidget {
  const SupabaseSetupRequiredApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'IronFuel setup',
    home: Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: EdgeInsets.all(24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Connect IronFuel to Supabase',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Create supabase_config.json in the project root '
                      'with SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY, then run:',
                    ),
                    SizedBox(height: 12),
                    SelectableText(
                      'flutter run -d edge '
                      '--dart-define-from-file=supabase_config.json',
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Apply the SQL migration in supabase/migrations '
                      'from the Supabase SQL Editor. Setup details are '
                      'in supabase/README.md.',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
