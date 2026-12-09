import 'dart:async';

import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/reports/state/reports_store.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class WorkerShell extends StatefulWidget {
  const WorkerShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  State<WorkerShell> createState() => _WorkerShellState();
}

class _WorkerShellState extends State<WorkerShell> {
  StreamSubscription<StoreEvent>? _sub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sub ??= WorkerScope.read(context).events.listen(_show);
  }

  void _show(StoreEvent e) {
    if (!mounted) return;
    final store = WorkerScope.read(context);
    if (store.user == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            e.text,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
          ),
          duration: Duration(seconds: e.undo != null ? 6 : 4),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          action: e.undo == null
              ? null
              : SnackBarAction(
                  label: store.t('res.undo'),
                  textColor: context.colors.accent,
                  onPressed: e.undo!,
                ),
        ),
      );
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    if (store.user == null) return const Scaffold(body: SizedBox.shrink());
    ReportsScope.read(context).startPolling(tab: store.user!.tabNo);
    final c = context.colors;
    final shell = widget.navigationShell;
    return ColoredBox(
      color: c.surfaceElevated,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Scaffold(
            body: shell,
            bottomNavigationBar: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.border)),
              ),
              child: NavigationBar(
                height: 78,
                selectedIndex: shell.currentIndex,
                onDestinationSelected: (i) => shell.goBranch(
                  i,
                  initialLocation: i == shell.currentIndex,
                ),
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.home_outlined, size: 28),
                    selectedIcon: const Icon(Icons.home_outlined, size: 28),
                    label: store.t('nav.home'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.fitness_center_outlined, size: 28),
                    selectedIcon: const Icon(
                      Icons.fitness_center_outlined,
                      size: 28,
                    ),
                    label: store.t('nav.sport'),
                  ),
                  NavigationDestination(
                    icon: Badge(
                      isLabelVisible: store.myBookings.isNotEmpty,
                      label: Text('${store.myBookings.length}'),
                      child: const Icon(Icons.event_note_outlined, size: 28),
                    ),
                    selectedIcon: const Icon(
                      Icons.event_note_outlined,
                      size: 28,
                    ),
                    label: store.t('nav.bookings'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.person_outline_rounded, size: 28),
                    selectedIcon: const Icon(
                      Icons.person_outline_rounded,
                      size: 28,
                    ),
                    label: store.t('nav.profile'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
