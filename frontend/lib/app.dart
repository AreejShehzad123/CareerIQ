import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_controller.dart';
import 'shared/widgets/brand_splash.dart';

class CareerIqApp extends ConsumerWidget {
  const CareerIqApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'CareerIQ',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: router,
      // Show branded splash while bootstrap (reading stored tokens) is in
      // progress. Prevents the ugly blank frame on app cold start.
      builder: (context, child) {
        final loading = ref.watch(
          authControllerProvider.select((s) => s.loading),
        );
        if (loading) {
          return const BrandSplash();
        }
        return child ?? const SizedBox.shrink();
      },
    );
  }
}
