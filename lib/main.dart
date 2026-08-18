import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/link_provider.dart';
import 'providers/album_provider.dart';
import 'providers/wallet_provider.dart';
import 'providers/coupon_provider.dart';
import 'providers/favourite_channels_provider.dart';
import 'providers/in_app_mini_player_provider.dart';
import 'providers/theme_provider.dart';
import 'services/playback_settings_service.dart';
import 'services/watch_history_service.dart';
import 'services/media_notification_service.dart';
import 'views/auth/login_screen.dart';
import 'views/main_layout_screen.dart';
import 'views/splash/splash_screen.dart';
import 'providers/app_lock_provider.dart';
import 'views/auth/app_lock_screen.dart';
import 'widgets/in_app_mini_player_bar.dart';
import 'utils/constants.dart';

class _MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = _MyHttpOverrides();

  // Boost image cache capacity for butter-smooth scrolling & instant rendering
  PaintingBinding.instance.imageCache.maximumSize = 300;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 150 * 1024 * 1024;

  // Safe startup initializations with error handling
  try {
    await PlaybackSettingsService.loadSettings();
    await WatchHistoryService.loadAll();
  } catch (e) {
    debugPrint("PlaybackSettings / WatchHistory error: $e");
  }

  try {
    await MediaNotificationService.init();
  } catch (e) {
    debugPrint("MediaNotification error: $e");
  }

  // Lock to portrait
  try {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  } catch (_) {}

  // Transparent system UI bars
  try {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF26282B),
      systemNavigationBarIconBrightness: Brightness.light,
    ));
  } catch (_) {}

  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint("Firebase initialization note: $e");
  }

  runApp(const LinkSaverApp());
}

/// Global bouncy scroll everywhere
class _AppScrollBehavior extends ScrollBehavior {
  const _AppScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child; // Use custom scrollbar from theme
}

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class LinkSaverApp extends StatelessWidget {
  const LinkSaverApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => LinkProvider()),
        ChangeNotifierProvider(create: (_) => AlbumProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
        ChangeNotifierProvider(create: (_) => CouponProvider()),
        ChangeNotifierProvider(create: (_) => FavouriteChannelsProvider()),
        ChangeNotifierProvider(create: (_) => AppLockProvider()),
        ChangeNotifierProvider(create: (_) => InAppMiniPlayerProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            navigatorKey: appNavigatorKey,
            title: 'LinkStream',
            debugShowCheckedModeBanner: false,
            theme: themeProvider.themeData,
            scrollBehavior: const _AppScrollBehavior(),
            builder: (context, child) {
              return AppLockLifecycleWrapper(
                child: Stack(
                  children: [
                    ?child,
                    const Positioned.fill(
                      child: InAppMiniPlayerBar(),
                    ),
                  ],
                ),
              );
            },
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}

class AppLockLifecycleWrapper extends StatefulWidget {
  final Widget child;
  const AppLockLifecycleWrapper({super.key, required this.child});

  @override
  State<AppLockLifecycleWrapper> createState() => _AppLockLifecycleWrapperState();
}

class _AppLockLifecycleWrapperState extends State<AppLockLifecycleWrapper> with WidgetsBindingObserver {
  bool _isBackgrounded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lockProvider = context.read<AppLockProvider>();

    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden || state == AppLifecycleState.inactive) {
      if (!_isBackgrounded) {
        setState(() {
          _isBackgrounded = true;
        });
      }

      // 1. Timed or Instant App Lock on pause/minimize
      lockProvider.onAppPaused();

      // 2. Stop hidden audio if mini player is not visible
      try {
        final miniPlayer = context.read<InAppMiniPlayerProvider>();
        if (!miniPlayer.isVisible) {
          miniPlayer.forcePauseIfInvisible();
        }
      } catch (_) {}
    } else if (state == AppLifecycleState.resumed) {
      if (_isBackgrounded) {
        setState(() {
          _isBackgrounded = false;
        });
      }

      // Check background elapsed time against configured lock delay
      lockProvider.onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lockProvider = context.watch<AppLockProvider>();

    if (!lockProvider.isInitialized) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.primaryLight)),
      );
    }

    final isLocked = lockProvider.isLockEnabled && !lockProvider.isUnlocked;
    final showBlackCurtain = _isBackgrounded && lockProvider.isLockEnabled && lockProvider.isBlackScreenOnMinimize;

    return Stack(
      children: [
        widget.child,
        if (showBlackCurtain)
          const Positioned.fill(
            child: ColoredBox(
              color: Colors.black,
            ),
          ),
        if (isLocked && !showBlackCurtain)
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              child: AppLockScreen(
                mode: AppLockMode.unlock,
                onSuccess: () {
                  lockProvider.setUnlocked(true);
                },
              ),
            ),
          ),
      ],
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (!auth.isAuthInitialized) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primaryLight),
        ),
      );
    }

    if (auth.isAuthenticated) {
      // Load favourite channels for this user
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.read<FavouriteChannelsProvider>().load(auth.userModel.uid);
      });
      return const MainLayoutScreen();
    }
    return const LoginScreen();
  }
}