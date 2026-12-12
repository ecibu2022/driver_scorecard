import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/format/relative_time.dart';
import '../../core/network/api_failure.dart';
import '../../core/theme/brand_colors.dart';
import '../../core/widgets/brand_mark.dart';
import '../auth/presentation/auth_cubit.dart';
import '../dashboard/data/models.dart';
import '../dashboard/presentation/dashboard_cubit.dart';
import '../dashboard/presentation/dashboard_page.dart';
import '../dashboard/presentation/measure_widgets.dart';
import '../records/presentation/records_hub.dart';
import 'profile_view.dart';
import 'settings_view.dart';

enum Section {
  scorecard(
    'Score Card',
    'Score Card',
    Icons.dashboard_outlined,
    Icons.dashboard,
  ),
  records(
    'Records',
    'Records',
    Icons.receipt_long_outlined,
    Icons.receipt_long,
  ),
  profile('Profile', 'Profile', Icons.person_outline, Icons.person),
  settings('Settings', 'Settings', Icons.settings_outlined, Icons.settings);

  const Section(this.title, this.navLabel, this.icon, this.selectedIcon);

  final String title;
  final String navLabel;
  final IconData icon;
  final IconData selectedIcon;
}

/// Everything after sign-in: a sidebar and the sections it switches
/// between. Sections switch in place (no route, no loading), and each one
/// keeps its scroll position, so moving around feels instant.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  /// Sidebar stays open from this width (landscape tablets, desktops).
  static const permanentSidebarWidth = 1000.0;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _scaffold = GlobalKey<ScaffoldState>();
  Section _section = Section.scorecard;
  Area? _recordsArea;

  /// Whether the Records dropdown in the sidebar is open. It closes when
  /// the driver goes to any other section.
  bool _recordsOpen = false;

  /// Sections are built the first time they are opened, then kept.
  final _visited = <Section>{Section.scorecard};

  void _go(Section s, {Area? area}) {
    if (_scaffold.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
    setState(() {
      _section = s;
      _visited.add(s);
      if (area != null) _recordsArea = area;
      if (s != Section.records) _recordsOpen = false;
    });
  }

  Future<void> _confirmSignOut() async {
    if (_scaffold.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
    final auth = context.read<AuthCubit>();
    final driver = context.read<DashboardCubit>().state.snapshot?.driver;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (_) => SignOutSheet(name: driver?.displayName),
    );
    if (ok == true) await auth.signOut();
  }

  bool _leaving = false;

  /// Back on the Score Card: close the app, sign out, or stay.
  Future<void> _confirmLeave() async {
    if (_leaving) return; // a second back while the sheet opens
    _leaving = true;
    final auth = context.read<AuthCubit>();
    final choice = await showModalBottomSheet<LeaveChoice>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (_) => const LeaveSheet(),
    );
    _leaving = false;
    switch (choice) {
      case LeaveChoice.close:
        await SystemNavigator.pop();
      case LeaveChoice.signOut:
        await auth.signOut();
      case LeaveChoice.stay || null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final permanent =
        MediaQuery.sizeOf(context).width >= HomeShell.permanentSidebarWidth;
    final snapshot = context.select((DashboardCubit c) => c.state.snapshot);
    final driver = snapshot?.driver;
    final areas = driver == null
        ? const <Area>[]
        : (driver.areas.isNotEmpty
              ? driver.areas
              : [for (final a in snapshot!.performance.areas) a.area]);
    final period = driver?.period.from != null
        ? driver!.period
        : (snapshot?.performance.period ?? const Period());

    final sidebar = AppSidebar(
      selected: _section,
      selectedArea: _section == Section.records ? _recordsArea : null,
      areas: areas,
      recordsOpen: _recordsOpen,
      onToggleRecords: () {
        // No areas to list yet: go straight to Records instead.
        if (areas.isEmpty) return _go(Section.records);
        setState(() => _recordsOpen = !_recordsOpen);
      },
      onSelect: _go,
      onSignOut: _confirmSignOut,
    );

    final body = _FadeOnSwitch(
      index: _section.index,
      child: IndexedStack(
        index: _section.index,
        children: [
          for (final s in Section.values)
            if (!_visited.contains(s))
              const SizedBox.shrink()
            else
              switch (s) {
                Section.scorecard => DashboardView(
                  onOpenArea: (a) => _go(Section.records, area: a),
                ),
                Section.records => RecordsHub(
                  areas: areas,
                  period: period,
                  selected:
                      _recordsArea ??
                      (areas.isEmpty ? Area.unknown : areas.first),
                  onSelect: (a) => setState(() => _recordsArea = a),
                ),
                Section.profile => const ProfileView(),
                Section.settings => const SettingsView(),
              },
        ],
      ),
    );

    final scaffold = Scaffold(
      key: _scaffold,
      drawer: permanent ? null : Drawer(width: 304, child: sidebar),
      appBar: AppBar(
        automaticallyImplyLeading: !permanent,
        title: Text(_section.title),
        actions: [
          if (_section == Section.scorecard || _section == Section.profile)
            BlocSelector<DashboardCubit, DashboardState, bool>(
              selector: (s) => s.loading,
              builder: (context, loading) => PopupMenuButton<VoidCallback>(
                tooltip: 'More options',
                icon: const Icon(Icons.more_vert),
                onSelected: (action) => action(),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    enabled: !loading,
                    value: () => context.read<DashboardCubit>().refresh(),
                    child: const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.refresh),
                      title: Text('Refresh'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      body: body,
    );

    return BlocListener<AuthCubit, AuthState>(
      // Signed in again after the session ended: fetch fresh data.
      listenWhen: (a, b) =>
          a.sessionEnded && !b.sessionEnded && b.status == AuthStatus.signedIn,
      listener: (context, _) => context.read<DashboardCubit>().load(),
      child: PopScope(
        // Back goes to the Score Card first; there, it asks before leaving.
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_section != Section.scorecard) {
            _go(Section.scorecard);
          } else {
            _confirmLeave();
          }
        },
        child: permanent
            ? Row(
                children: [
                  SizedBox(width: 296, child: sidebar),
                  const VerticalDivider(width: 1),
                  Expanded(child: scaffold),
                ],
              )
            : scaffold,
      ),
    );
  }
}

/// The sidebar: who is signed in and how fresh their data is, the main
/// sections, a shortcut to each area's records, and sign out at the bottom.
class AppSidebar extends StatelessWidget {
  const AppSidebar({
    super.key,
    required this.selected,
    required this.selectedArea,
    required this.areas,
    required this.onSelect,
    required this.onSignOut,
    this.recordsOpen = false,
    this.onToggleRecords,
  });

  final Section selected;
  final Area? selectedArea;
  final List<Area> areas;
  final bool recordsOpen;
  final VoidCallback? onToggleRecords;
  final void Function(Section, {Area? area}) onSelect;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // A Material, not a coloured box: list tiles draw their highlight and
    // ripples on the nearest Material.
    return Material(
      color: scheme.surfaceContainerLowest,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _SidebarHeader(
              onOpenProfile: () => onSelect(Section.profile),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            sliver: SliverList.list(
              children: [
                _NavItem(
                  section: Section.scorecard,
                  selected: selected == Section.scorecard,
                  onTap: () => onSelect(Section.scorecard),
                ),
                // A dropdown: tapping Records shows the driver's areas.
                _NavItem(
                  section: Section.records,
                  selected: selected == Section.records && !recordsOpen,
                  expanded: areas.isEmpty ? null : recordsOpen,
                  onTap: onToggleRecords ?? () => onSelect(Section.records),
                ),
                ClipRect(
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: recordsOpen && areas.isNotEmpty
                        ? Padding(
                            padding: const EdgeInsets.only(left: 20),
                            child: Column(
                              children: [
                                for (final a in areas.where(
                                  (a) => a != Area.unknown,
                                ))
                                  _SubItem(
                                    area: a,
                                    selected:
                                        selected == Section.records &&
                                        selectedArea == a,
                                    onTap: () =>
                                        onSelect(Section.records, area: a),
                                  ),
                              ],
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                  child: Divider(),
                ),
                _NavItem(
                  section: Section.profile,
                  selected: selected == Section.profile,
                  onTap: () => onSelect(Section.profile),
                ),
                _NavItem(
                  section: Section.settings,
                  selected: selected == Section.settings,
                  onTap: () => onSelect(Section.settings),
                ),
              ],
            ),
          ),
          // Sign out sits at the bottom when there is room, and scrolls into
          // view when there is not (small phones, large text).
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // A plain row, not a ListTile: its height is measured
                        // exactly, which this bottom-pinned area relies on.
                        InkWell(
                          onTap: onSignOut,
                          borderRadius: BorderRadius.circular(12),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 52),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.logout, color: scheme.error),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Text(
                                      'Sign Out',
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            color: scheme.error,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Klan Logistics · Driver Score Card',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarHeader extends StatelessWidget {
  const _SidebarHeader({required this.onOpenProfile});

  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<DashboardCubit>().state;
    final sessionEnded = context.select((AuthCubit c) => c.state.sessionEnded);
    final driver = state.snapshot?.driver;
    final name = driver?.displayName ?? 'Driver';
    final vehicle = [
      driver?.vehicle,
      driver?.vehicleClass,
    ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' · ');
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();

    final failure = state.failure;
    final (Color dot, String status) = switch (()) {
      _ when state.loading => (BrandColors.cyan, 'Updating…'),
      _ when sessionEnded => (const Color(0xFFFFB68A), 'Session ended'),
      _ when failure is OfflineFailure || failure is TimeoutFailure => (
        const Color(0xFFFFB68A),
        'Offline · saved '
            '${state.snapshot == null ? 'nothing yet' : RelativeTime.ago(state.snapshot!.syncedAt)}',
      ),
      _ when state.snapshot != null => (
        const Color(0xFF8BDBA4),
        'Updated ${RelativeTime.ago(state.snapshot!.syncedAt)}',
      ),
      _ => (Colors.white54, 'Not synced yet'),
    };

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BrandColors.purple, Color(0xFF3A1B50)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  KlanBrand.markWhite(height: 22),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Driver Score Card',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: Colors.white70,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Semantics(
                label: 'Signed in as $name. Open profile',
                button: true,
                excludeSemantics: true,
                child: InkWell(
                  onTap: onOpenProfile,
                  borderRadius: BorderRadius.circular(12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: CircleAvatar(
                          radius: 28,
                          backgroundColor: BrandColors.cyan,
                          foregroundColor: BrandColors.navy,
                          child: Text(
                            initials.isEmpty ? '?' : initials,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 20,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (vehicle.isNotEmpty)
                              Text(
                                vehicle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: dot,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          status,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.section,
    required this.selected,
    required this.onTap,
    this.expanded,
  });

  final Section section;
  final bool selected;
  final VoidCallback onTap;

  /// For a dropdown item: whether it is open. Null for a plain link.
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: ListTile(
        selected: selected,
        selectedTileColor: scheme.primaryContainer,
        selectedColor: scheme.onPrimaryContainer,
        iconColor: scheme.onSurfaceVariant,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Icon(selected ? section.selectedIcon : section.icon),
        title: Text(
          section.navLabel,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
          ),
        ),
        trailing: expanded == null
            ? null
            : AnimatedRotation(
                turns: expanded! ? 0.5 : 0,
                duration: const Duration(milliseconds: 220),
                child: const Icon(Icons.expand_more),
              ),
        onTap: onTap,
      ),
    );
  }
}

class _SubItem extends StatelessWidget {
  const _SubItem({
    required this.area,
    required this.selected,
    required this.onTap,
  });

  final Area area;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      selected: selected,
      selectedTileColor: scheme.primaryContainer.withValues(alpha: 0.6),
      selectedColor: scheme.onPrimaryContainer,
      iconColor: scheme.onSurfaceVariant,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      leading: Icon(areaIcon(area), size: 20),
      title: Text(area.title),
      onTap: onTap,
    );
  }
}

enum LeaveChoice { close, signOut, stay }

/// Shown when back is pressed on the Score Card, instead of the app just
/// closing: close it (still signed in), sign out, or stay.
class LeaveSheet extends StatelessWidget {
  const LeaveSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const size = Size.fromHeight(48);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Leave Driver Score Card?', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Close the app and stay signed in, or sign out. Signing out '
            'removes your saved Score Card from this phone.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.pop(context, LeaveChoice.close),
            style: FilledButton.styleFrom(minimumSize: size),
            child: const Text('Close app'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Navigator.pop(context, LeaveChoice.signOut),
            style: OutlinedButton.styleFrom(
              minimumSize: size,
              foregroundColor: scheme.error,
            ),
            child: const Text('Sign Out'),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.pop(context, LeaveChoice.stay),
            style: TextButton.styleFrom(minimumSize: size),
            child: const Text('Stay'),
          ),
        ],
      ),
    );
  }
}

/// Asks before signing out, because signing out deletes the saved data.
/// Kept to the minimum: what happens, then Cancel or Sign out.
class SignOutSheet extends StatelessWidget {
  const SignOutSheet({super.key, this.name});

  /// Kept for callers; the sheet no longer repeats the driver's name.
  final String? name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Sign Out?', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Your saved Score Card will be removed from this phone.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          // Side by side; stacked if large text leaves no room.
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 12,
            overflowSpacing: 8,
            overflowAlignment: OverflowBarAlignment.end,
            children: [
              OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(120, 48),
                ),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                  minimumSize: const Size(120, 48),
                ),
                child: const Text('Sign Out'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Fades the new section in when [index] changes. The sections stay in
/// their IndexedStack, so each keeps its state and scroll position.
class _FadeOnSwitch extends StatefulWidget {
  const _FadeOnSwitch({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_FadeOnSwitch> createState() => _FadeOnSwitchState();
}

class _FadeOnSwitchState extends State<_FadeOnSwitch>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
    value: 1,
  );
  late final _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);

  @override
  void didUpdateWidget(_FadeOnSwitch old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index &&
        !MediaQuery.of(context).disableAnimations) {
      _c.forward(from: 0.6);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _fade, child: widget.child);
}
