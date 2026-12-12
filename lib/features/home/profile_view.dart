import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/format/kampala_time.dart';
import '../../core/format/relative_time.dart';
import '../../core/layout/responsive.dart';
import '../../core/theme/brand_colors.dart';
import '../../core/widgets/appear.dart';
import '../../core/widgets/info_card.dart';
import '../dashboard/data/models.dart';
import '../dashboard/presentation/dashboard_cubit.dart';
import '../dashboard/presentation/measure_widgets.dart';

/// Who the driver is, from `/me`, shown exactly as the server sends it.
/// Missing values show as a dash rather than being guessed.
class ProfileView extends StatelessWidget {
  const ProfileView({super.key});

  static const missing = '—';

  @override
  Widget build(BuildContext context) {
    final snapshot = context.select((DashboardCubit c) => c.state.snapshot);
    if (snapshot == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final driver = snapshot.driver;
    final period = driver.period.from != null
        ? driver.period
        : snapshot.performance.period;
    String text(String? v) =>
        v == null || v.trim().isEmpty ? missing : v.trim();

    return LayoutBuilder(
      builder: (context, c) {
        final size = WindowSize.of(c.maxWidth);
        return ListView(
          padding: size.pagePadding,
          children: [
            MaxWidth(
              maxWidth: 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ScrollReveal(child: _ProfileCard(driver: driver)),
                  SizedBox(height: size.gap),
                  ScrollReveal(
                    order: 1,
                    child: InfoCard(
                      title: 'Details',
                      subtitle: 'As recorded by Klan Logistics',
                      padContent: false,
                      child: Column(
                        children: [
                          _Row(
                            icon: Icons.local_shipping_outlined,
                            label: 'Vehicle',
                            value: text(driver.vehicle),
                          ),
                          _Row(
                            icon: Icons.category_outlined,
                            label: 'Vehicle class',
                            value: text(driver.vehicleClass),
                          ),
                          _Row(
                            icon: Icons.description_outlined,
                            label: 'Contract',
                            value: text(driver.contract),
                          ),
                          _Row(
                            icon: Icons.date_range_outlined,
                            label: 'Scorecard period',
                            value: period.from != null && period.to != null
                                ? '${KampalaTime.calendarDate(period.from!)} – '
                                      '${KampalaTime.calendarDate(period.to!)}'
                                : missing,
                          ),
                          _Row(
                            icon: Icons.sync,
                            label: 'Updated on this phone',
                            value: RelativeTime.ago(snapshot.syncedAt),
                          ),
                          if (snapshot.dataAsOf != null)
                            _Row(
                              icon: Icons.cloud_done_outlined,
                              label: 'Data as of',
                              value:
                                  '${KampalaTime.dateTime(snapshot.dataAsOf!)} '
                                  '(Kampala)',
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (driver.areas.isNotEmpty) ...[
                    SizedBox(height: size.gap),
                    ScrollReveal(
                      order: 2,
                      child: InfoCard(
                        title: 'Scored areas',
                        subtitle:
                            '${driver.areas.length} '
                            '${driver.areas.length == 1 ? 'area' : 'areas'}',
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final a in driver.areas)
                              Chip(
                                avatar: Icon(areaIcon(a), size: 18),
                                label: Text(a.title),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A cover band, the avatar overlapping it, then name and headline.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.driver});

  final Driver driver;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final card = theme.cardTheme.color ?? theme.colorScheme.surface;
    final headline = [
      driver.vehicle,
      driver.vehicleClass,
    ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' · ');
    const cover = 72.0, avatar = 44.0;

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                height: cover,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [BrandColors.purple, BrandColors.blue],
                  ),
                ),
              ),
              Positioned(
                left: 16,
                top: cover - avatar,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: card,
                    shape: BoxShape.circle,
                  ),
                  child: DriverAvatar(name: driver.displayName, radius: avatar),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, avatar + 12, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    driver.displayName,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (headline.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(headline, style: theme.textTheme.bodyLarge),
                ],
                const SizedBox(height: 4),
                Text(
                  'Driver · Klan Logistics',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return MergeSemantics(
      child: Column(
        children: [
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 22, color: muted),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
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

/// The driver's initials in a cyan circle.
class DriverAvatar extends StatelessWidget {
  const DriverAvatar({super.key, required this.name, this.radius = 24});

  final String name;
  final double radius;

  static String initialsOf(String name) => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => w[0].toUpperCase())
      .join();

  @override
  Widget build(BuildContext context) {
    final initials = initialsOf(name);
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: BrandColors.cyan,
        foregroundColor: BrandColors.navy,
        child: Text(
          initials.isEmpty ? '?' : initials,
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: radius * 0.7),
        ),
      ),
    );
  }
}
