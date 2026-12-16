import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/core/widgets/app_error_banner.dart';
import 'package:trill_covoit/core/widgets/app_error_state.dart';
import 'package:trill_covoit/features/user/edit_profile_screen.dart';
import 'package:trill_covoit/features/user/user_profile.dart';
import 'package:trill_covoit/features/user/user_provider.dart';
import 'package:trill_covoit/features/vehicles/vehicles_screen.dart';

typedef PickedPhoto = ({List<int> bytes, String filename});
typedef PhotoPickerCallback = Future<PickedPhoto?> Function(ImageSource source);

class UserProfileScreen extends StatefulWidget {
  final PhotoPickerCallback? pickImage;
  final VoidCallback? onLogout;

  const UserProfileScreen({super.key, this.pickImage, this.onLogout});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<UserProvider>().loadProfile();
    });
  }

  Future<PickedPhoto?> _pickPhoto(ImageSource source) async {
    if (widget.pickImage != null) {
      return widget.pickImage!(source);
    }
    final picked = await _imagePicker.pickImage(
      source: source,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 85,
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    return (bytes: bytes, filename: picked.name);
  }

  Future<void> _openPhotoOptions(UserProfile profile) async {
    final hasPhoto =
        profile.photoUrl != null && profile.photoUrl!.trim().isNotEmpty;
    final colors = Theme.of(context).colorScheme;

    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choisir depuis la galerie'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _handleUpdatePhoto(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Prendre une photo'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _handleUpdatePhoto(ImageSource.camera);
              },
            ),
            if (hasPhoto)
              ListTile(
                leading: Icon(Icons.delete_outline, color: colors.error),
                title: Text(
                  'Supprimer la photo',
                  style: TextStyle(color: colors.error),
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _handleDeletePhoto();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleUpdatePhoto(ImageSource source) async {
    final photo = await _pickPhoto(source);
    if (photo == null || !mounted) return;

    final provider = context.read<UserProvider>();
    final ok = await provider.updatePhoto(
      bytes: photo.bytes,
      filename: photo.filename,
    );
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Photo de profil mise à jour.'
              : (provider.updateErrorMessage ??
                    'Impossible de mettre à jour la photo.'),
        ),
      ),
    );
  }

  Future<void> _handleDeletePhoto() async {
    final provider = context.read<UserProvider>();
    final ok = await provider.deletePhoto();
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Photo de profil supprimée.'
              : (provider.updateErrorMessage ??
                    'Impossible de supprimer la photo.'),
        ),
      ),
    );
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
          if (widget.onLogout != null)
            IconButton(
              key: const ValueKey('profile-logout-button'),
              icon: const Icon(Icons.logout),
              tooltip: 'Se déconnecter',
              onPressed: widget.onLogout,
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
      return AppErrorState(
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
          _ProfileHeader(
            profile: profile,
            isUpdatingPhoto: provider.isUpdating,
            onTapAvatar: provider.isUpdating
                ? null
                : () => _openPhotoOptions(profile),
          ),
          const SizedBox(height: AppSpace.s16),
          const Divider(),
          const SizedBox(height: AppSpace.s16),
          _ProfileBioSection(bio: profile.bio),
          const SizedBox(height: AppSpace.s24),
          _VehiclesEntryCard(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const VehiclesScreen()),
              );
            },
          ),
          const SizedBox(height: AppSpace.s24),
          _MemberSinceRow(createdAt: profile.createdAt),
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final UserProfile profile;
  final bool isUpdatingPhoto;
  final VoidCallback? onTapAvatar;

  const _ProfileHeader({
    required this.profile,
    required this.isUpdatingPhoto,
    this.onTapAvatar,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final showEmailSubtitle = profile.displayName != profile.email;

    return Column(
      children: [
        _ProfileAvatar(
          profile: profile,
          isUpdating: isUpdatingPhoto,
          onTap: onTapAvatar,
        ),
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
  final bool isUpdating;
  final VoidCallback? onTap;

  const _ProfileAvatar({
    required this.profile,
    this.isUpdating = false,
    this.onTap,
  });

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

    final avatar = (photoUrl == null || photoUrl.isEmpty)
        ? fallback()
        : ClipOval(
            child: Image.network(
              photoUrl,
              width: 88,
              height: 88,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback(),
            ),
          );

    return Tooltip(
      message: 'Modifier la photo de profil',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Stack(
          alignment: Alignment.center,
          children: [
            avatar,
            if (isUpdating)
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.4),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: colors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    width: 2,
                  ),
                ),
                child: Icon(
                  Icons.camera_alt_outlined,
                  size: 16,
                  color: colors.onPrimary,
                ),
              ),
            ),
          ],
        ),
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

class _VehiclesEntryCard extends StatelessWidget {
  final VoidCallback onTap;

  const _VehiclesEntryCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(Icons.directions_car_outlined, color: colors.primary),
        title: Text(
          'Mes véhicules',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
        trailing: Icon(
          Icons.chevron_right,
          color: colors.onSurface.withValues(alpha: 0.65),
        ),
        onTap: onTap,
      ),
    );
  }
}
