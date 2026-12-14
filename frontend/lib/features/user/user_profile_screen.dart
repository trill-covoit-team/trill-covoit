import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/core/widgets/app_error_banner.dart';
import 'package:trill_covoit/features/user/edit_profile_screen.dart';
import 'package:trill_covoit/features/user/user_profile.dart';
import 'package:trill_covoit/features/user/user_provider.dart';

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<UserProvider>().loadProfile();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UserProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mon profil'),
        actions: [
          if (provider.profile != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Modifier le profil',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        EditProfileScreen(profile: provider.profile!),
                  ),
                );
              },
            ),
        ],
      ),
      body: _buildBody(context, provider),
    );
  }

  Widget _buildBody(BuildContext context, UserProvider provider) {
    if (provider.isLoading && provider.profile == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.errorMessage != null && provider.profile == null) {
      return _ErrorState(
        message: provider.errorMessage!,
        onRetry: () => context.read<UserProvider>().loadProfile(),
      );
    }

    final profile = provider.profile;
    if (profile == null) {
      return const SizedBox.shrink();
    }

    return RefreshIndicator(
      onRefresh: () => context.read<UserProvider>().loadProfile(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s16,
          vertical: AppSpace.s24,
        ),
        children: [
          if (provider.errorMessage != null) ...[
            AppErrorBanner(message: provider.errorMessage!),
            const SizedBox(height: AppSpace.s16),
          ],
          _ProfileHeader(profile: profile),
          const SizedBox(height: AppSpace.s16),
          const Divider(),
          const SizedBox(height: AppSpace.s16),
          _ProfileBioSection(bio: profile.bio),
          const SizedBox(height: AppSpace.s24),
          _MemberSinceRow(createdAt: profile.createdAt),
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final UserProfile profile;

  const _ProfileHeader({required this.profile});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final showEmailSubtitle = profile.displayName != profile.email;

    return Column(
      children: [
        _ProfileAvatar(profile: profile),
        const SizedBox(height: AppSpace.s12),
        Text(
          profile.displayName,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          textAlign: TextAlign.center,
        ),
        if (showEmailSubtitle) ...[
          const SizedBox(height: AppSpace.s4),
          Text(
            profile.email,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurface.withValues(alpha: 0.65),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  final UserProfile profile;

  const _ProfileAvatar({required this.profile});

  String get _initials {
    final first = profile.firstName?.trim();
    final last = profile.lastName?.trim();
    if (first != null && first.isNotEmpty) {
      final lastInitial = (last != null && last.isNotEmpty) ? last[0] : '';
      return '${first[0]}$lastInitial'.toUpperCase();
    }
    return profile.email[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final photoUrl = profile.photoUrl?.trim();

    Widget fallback() => CircleAvatar(
      radius: 44,
      backgroundColor: colors.secondaryContainer,
      foregroundColor: colors.onSecondaryContainer,
      child: Text(
        _initials,
        style: Theme.of(
          context,
        ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    );

    if (photoUrl == null || photoUrl.isEmpty) {
      return fallback();
    }

    return ClipOval(
      child: Image.network(
        photoUrl,
        width: 88,
        height: 88,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      ),
    );
  }
}

class _ProfileBioSection extends StatelessWidget {
  final String? bio;

  const _ProfileBioSection({required this.bio});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasBio = bio != null && bio!.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'À propos',
          style: theme.textTheme.titleSmall?.copyWith(
            color: colors.onSurface.withValues(alpha: 0.7),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppSpace.s8),
        Text(
          hasBio ? bio!.trim() : 'Aucune bio renseignée.',
          style: theme.textTheme.bodyLarge?.copyWith(
            height: 1.5,
            fontStyle: hasBio ? null : FontStyle.italic,
            color: hasBio ? null : colors.onSurface.withValues(alpha: 0.55),
          ),
        ),
      ],
    );
  }
}

class _MemberSinceRow extends StatelessWidget {
  final DateTime createdAt;

  const _MemberSinceRow({required this.createdAt});

  static const _frenchMonths = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];

  String _formatDate(DateTime date) {
    final month = _frenchMonths[date.month - 1];
    return '$month ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Row(
      children: [
        Icon(
          Icons.calendar_today_outlined,
          size: 15,
          color: colors.onSurface.withValues(alpha: 0.5),
        ),
        const SizedBox(width: AppSpace.s8),
        Text(
          'Membre depuis ${_formatDate(createdAt.toLocal())}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurface.withValues(alpha: 0.55),
          ),
        ),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: colors.error),
            const SizedBox(height: AppSpace.s12),
            Text(
              message,
              style: theme.textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.s16),
            FilledButton(onPressed: onRetry, child: const Text('Réessayer')),
          ],
        ),
      ),
    );
  }
}
