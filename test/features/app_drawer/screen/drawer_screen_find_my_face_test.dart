import 'package:beige/app/assets.dart';
import 'package:beige/app/route_names.dart';
import 'package:beige/core/providers/core_providers.dart';
import 'package:beige/core/providers/guest_mode_provider.dart';
import 'package:beige/features/app_drawer/screen/drawer_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../helpers/pump_app.dart';

void main() {
  Future<ProviderContainer> pumpDrawer(WidgetTester tester) async {
    final prefs = await createMockPrefs({'isLoggedIn': true, 'name': 'Kay'});
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    final scaffoldKey = GlobalKey<ScaffoldState>();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          name: RouteNames.home,
          builder: (_, _) => Scaffold(
            key: scaffoldKey,
            drawer: const DrawerScreen(),
            body: const Text('Home page'),
          ),
        ),
        GoRoute(
          path: '/find-my-face',
          name: RouteNames.findMyFace,
          builder: (_, _) => const Scaffold(body: Text('Find My Face page')),
        ),
      ],
    );
    addTearDown(router.dispose);
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    scaffoldKey.currentState!.openDrawer();
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('drawer lists Find My Face with its SVG icon', (tester) async {
    await pumpDrawer(tester);

    final tile = find.ancestor(
      of: find.text('Find My Face'),
      matching: find.byType(ListTile),
    );
    expect(tile, findsOneWidget);
    expect(
      find.descendant(
        of: tile,
        matching: find.byWidgetPredicate(
          (w) =>
              w is SvgPicture &&
              w.bytesLoader is SvgAssetLoader &&
              (w.bytesLoader as SvgAssetLoader).assetName ==
                  AppAssets.inactiveFindMyFace,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('tapping it goes to the screen as a top-level destination', (
    tester,
  ) async {
    await pumpDrawer(tester);
    await tester.tap(find.text('Find My Face'));
    await tester.pumpAndSettle();

    expect(find.text('Find My Face page'), findsOneWidget);
    final router = GoRouter.of(tester.element(find.text('Find My Face page')));
    expect(router.canPop(), isFalse);
  });

  testWidgets('guests get the login prompt instead', (tester) async {
    final container = await pumpDrawer(tester);
    container.read(guestModeProvider.notifier).enter();
    await tester.pump();

    await tester.tap(find.text('Find My Face'));
    await tester.pumpAndSettle();
    expect(find.text('Find My Face page'), findsNothing);
  });
}
