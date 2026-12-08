import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../auth/domain/auth_models.dart';
import '../data/profile_repository.dart';

/// The user's photo, or their initials on the accent circle while loading, offline, or with no photo.
class ProfileAvatar extends ConsumerWidget {
  const ProfileAvatar({super.key, required this.user, this.radius = 26});

  final AuthUser? user;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(avatarUrlProvider).value;
    final initials = Text(
      user?.initials ?? '?',
      style: AppTypography.headlineSm.copyWith(color: AppColors.onAccent, fontSize: radius * 0.75),
    );
    return Semantics(
      image: true,
      label: url == null ? 'Profile initials' : 'Profile photo',
      child: CircleAvatar(
        radius: radius,
        backgroundColor: AppColors.accent,
        foregroundImage: url == null ? null : NetworkImage(url),
        onForegroundImageError: url == null ? null : (_, _) {},
        child: initials,
      ),
    );
  }
}
