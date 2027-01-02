import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../controllers/auth_controller.dart';
import '../controllers/profile_controller.dart';
import '../map/equal_earth.dart';
import '../map/world_map_painter.dart';
import '../map/world_map_view.dart';
import '../models/profile.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/empty_state.dart';
import '../widgets/stats.dart';
import 'form_errors.dart';

/// My Profile (design S8): the header, then the Map | Trips | Drafts tabs.
///
/// The top bar comes from the logged-in user (AuthController), so it shows
/// at once. The rest waits for GET_MY_PROFILE (ProfileController): a
/// spinner, then the profile, or an error with Retry (design §5.3).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    final profile = ref.watch(profileControllerProvider);

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: user == null
            ? null
            : _UsernameTitle(username: user.username, private: user.isPrivate),
        actions: [
          IconButton(
            tooltip: 'Settings and activity',
            icon: const Icon(PhosphorIconsRegular.list),
            onPressed: () => context.push('/profile/settings'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: profile.when(
          // null: logged out, and the router is already opening Welcome.
          data: (profile) => profile == null
              ? const SizedBox.shrink()
              : _ProfileBody(profile: profile),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: SingleChildScrollView(
              child: EmptyState(
                icon: PhosphorIconsRegular.warningCircle,
                title: "Couldn't load your profile",
                message: generalErrorMessage(error),
                action: FilledButton(
                  style: compactButtonStyle(),
                  onPressed: () => ref
                      .read(profileControllerProvider.notifier)
                      .loadProfile(),
                  child: const Text('Retry'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "@dana", and a lock if the account is private.
class _UsernameTitle extends StatelessWidget {
  final String username;
  final bool private;

  const _UsernameTitle({required this.username, required this.private});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            '@$username',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ),
        if (private) ...[
          const SizedBox(width: 6),
          const Icon(
            PhosphorIconsFill.lock,
            size: 18,
            color: AppColors.ink,
            semanticLabel: 'Private account',
          ),
        ],
      ],
    );
  }
}

/// The loaded profile: one scrolling page with the header, the tab bar,
/// and the open tab's part under it.
class _ProfileBody extends StatefulWidget {
  final Profile profile;

  const _ProfileBody({required this.profile});

  @override
  State<_ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends State<_ProfileBody>
    with SingleTickerProviderStateMixin {
  /// Which tab is open; Map (0) first. `vsync` runs the line's animation.
  late final _tabs = TabController(length: 3, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _Header(profile: profile)),
        SliverToBoxAdapter(
          child: TabBar(
            controller: _tabs,
            tabs: [
              _tab(PhosphorIconsRegular.mapTrifold, 'Map'),
              _tab(PhosphorIconsRegular.squaresFour, 'Trips'),
              _tab(PhosphorIconsRegular.notePencil, 'Drafts'),
            ],
          ),
        ),
        // Only this part is rebuilt when another tab is chosen.
        ListenableBuilder(
          listenable: _tabs,
          builder: (context, _) => switch (_tabs.index) {
            0 => SliverToBoxAdapter(child: _MapTab(profile: profile)),
            // FillRemaining: the message is centered in the space left.
            1 => const SliverFillRemaining(
              hasScrollBody: false,
              child: _TripsTab(),
            ),
            _ => const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: EmptyState.inDevelopment()),
            ),
          },
        ),
      ],
    );
  }

  /// An icon and a name on one line. On a narrow phone they shrink
  /// together instead of overflowing.
  static Tab _tab(IconData icon, String label) => Tab(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [Icon(icon, size: 20), const SizedBox(width: 6), Text(label)],
      ),
    ),
  );
}

/// The avatar, the name and the counts; the bio; the two buttons.
class _Header extends StatelessWidget {
  final Profile profile;

  const _Header({required this.profile});

  /// The two buttons are smaller than the 52-high form buttons.
  static final _smallButton = OutlinedButton.styleFrom(
    minimumSize: const Size.fromHeight(40),
    textStyle: const TextStyle(
      fontFamily: 'Outfit',
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final user = profile.user;
    final counts = profile.counts;
    final bio = profile.bio;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(name: user.displayName, size: 84),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    // On a narrow phone the 3 counts shrink together.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Stat(
                            value: '${counts.trips}',
                            label: Stat.plural(counts.trips, 'Trip', 'Trips'),
                          ),
                          const SizedBox(width: 24),
                          Stat(
                            value: '${counts.followers}',
                            label: Stat.plural(
                              counts.followers,
                              'Follower',
                              'Followers',
                            ),
                          ),
                          const SizedBox(width: 24),
                          Stat(
                            value: '${counts.following}',
                            label: 'Following',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (bio != null) ...[
            const SizedBox(height: 14),
            Text(
              bio,
              style: const TextStyle(fontSize: 15, color: AppColors.ink),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: _smallButton,
                  // The Edit Profile page comes in the next steps.
                  onPressed: () => showInDevelopment(context, 'Edit profile'),
                  child: const Text('Edit profile'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: _smallButton,
                  onPressed: () => showInDevelopment(context, 'Share profile'),
                  child: const Text('Share profile'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The Map tab: the world map card, and the 2 stats under it.
class _MapTab extends StatelessWidget {
  final Profile profile;

  const _MapTab({required this.profile});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        children: [
          _MapCard(visited: profile.visitedCountries),
          const SizedBox(height: 16),
          MapStats(
            countries: profile.countryCount,
            percent: profile.worldPercent,
          ),
        ],
      ),
    );
  }
}

/// A dark rounded card with the whole world (no gestures, no names).
/// A tap opens the full-page map.
class _MapCard extends StatelessWidget {
  final Set<String> visited;

  const _MapCard({required this.visited});

  static const _radius = BorderRadius.all(Radius.circular(20));

  @override
  Widget build(BuildContext context) {
    // The shadow is outside the clip, so it isn't cut off.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: _radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: _radius,
        child: Stack(
          children: [
            ColoredBox(
              color: MapColors.ocean,
              child: Padding(
                padding: const EdgeInsets.all(12),
                // The box has the map's own shape (about 2 : 1), so the
                // whole world fills it.
                child: AspectRatio(
                  aspectRatio: EqualEarth.bounds.size.aspectRatio,
                  child: WorldMapView(visited: visited),
                ),
              ),
            ),
            // A hint in the corner: the card opens the full map.
            const Positioned(
              top: 10,
              right: 10,
              child: Icon(
                PhosphorIconsRegular.arrowsOut,
                size: 18,
                color: MapColors.label,
              ),
            ),
            // The tap area is on top of the map, so its ripple shows.
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: Semantics(
                  button: true,
                  label: 'Open the full map',
                  child: InkWell(onTap: () => context.push('/profile/map')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The Trips tab, while there are no trips: a message and a way to start.
class _TripsTab extends StatelessWidget {
  const _TripsTab();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: EmptyState(
        icon: PhosphorIconsRegular.suitcaseRolling,
        title: 'No trips yet',
        message: 'Your published trips will show up here.',
        action: FilledButton.icon(
          style: compactButtonStyle(light: true),
          // The Create tab (In development until the Trips feature).
          onPressed: () => context.go('/create'),
          icon: const Icon(PhosphorIconsRegular.plus, size: 18),
          label: const Text('Create a trip'),
        ),
      ),
    );
  }
}
