import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/workspace_shell.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/kairon_sheet.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/domain/auth_models.dart';
import '../data/profile_repository.dart';
import 'profile_avatar.dart';

/// Edit profile: photo (add, replace, remove), name, and — for email accounts — a confirmed email change.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final _name = TextEditingController(text: ref.read(authControllerProvider)?.displayName);
  late final _email = TextEditingController(text: ref.read(authControllerProvider)?.email);
  bool _photoBusy = false;
  bool _nameBusy = false;
  bool _emailBusy = false;
  String? _nameError;
  String? _emailError;
  String? _emailSentTo;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _email.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _pickPhoto() async {
    final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['jpg', 'jpeg', 'png']);
    final file = res.singleOrNull;
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 5 * 1024 * 1024) {
      _toast('That photo is over 5 MB. Choose a smaller one.');
      return;
    }
    setState(() => _photoBusy = true);
    try {
      await ref
          .read(profileRepositoryProvider)
          .uploadAvatar(
            bytes,
            filename: file.name,
            mimeType: (file.extension ?? '').toLowerCase() == 'png' ? 'image/png' : 'image/jpeg',
          );
      ref.invalidate(avatarUrlProvider);
      _toast('Photo updated.');
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _removePhoto() async {
    setState(() => _photoBusy = true);
    try {
      await ref.read(profileRepositoryProvider).removeAvatar();
      ref.invalidate(avatarUrlProvider);
      _toast('Photo removed.');
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _saveName() async {
    final name = _name.text.trim();
    setState(() {
      _nameBusy = true;
      _nameError = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).updateDisplayName(name);
      await ref.read(profileRepositoryProvider).update(displayName: name);
      ref.invalidate(profileProvider);
      _toast('Name saved.');
    } on AuthFailure catch (e) {
      setState(() => _nameError = e.message);
    } on ApiException catch (e) {
      setState(() => _nameError = e.message);
    } finally {
      if (mounted) setState(() => _nameBusy = false);
    }
  }

  Future<void> _changeEmail() async {
    final email = _email.text.trim();
    setState(() {
      _emailBusy = true;
      _emailError = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).requestEmailChange(email);
      setState(() => _emailSentTo = email);
    } on AuthFailure catch (e) {
      setState(() => _emailError = e.message);
    } finally {
      if (mounted) setState(() => _emailBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider);
    final hasPhoto = ref.watch(avatarUrlProvider).value != null;
    final isGoogle = user?.provider == AuthProvider.google;
    final name = _name.text.trim();
    final email = _email.text.trim();
    final nameChanged = name.isNotEmpty && name.length <= 80 && name != user?.displayName;
    final emailChanged = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email) && email != user?.email;

    return Scaffold(
      appBar: const WorkspaceDetailAppBar(breadcrumb: 'Edit profile'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, AppSpacing.xxl),
        children: [
          Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                ProfileAvatar(user: user, radius: 48),
                if (_photoBusy)
                  const SizedBox.square(
                    dimension: 96,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accent),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: _photoBusy ? null : _pickPhoto,
                icon: const Icon(Symbols.photo_camera, size: 18),
                label: Text(hasPhoto ? 'Change photo' : 'Add photo'),
              ),
              if (hasPhoto)
                TextButton(
                  onPressed: _photoBusy ? null : _removePhoto,
                  style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
                  child: const Text('Remove'),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'PNG or JPEG, up to 5 MB. Only you can see it.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xl),
          const FieldLabel('Name'),
          TextField(
            controller: _name,
            maxLength: 80,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(counterText: ''),
          ),
          if (_nameError != null) ...[const SizedBox(height: AppSpacing.sm), FormErrorText(_nameError!)],
          const SizedBox(height: AppSpacing.md),
          SheetSubmitButton(label: 'Save name', busy: _nameBusy, onPressed: nameChanged ? _saveName : null),
          const SizedBox(height: AppSpacing.xl),
          const FieldLabel('Email'),
          if (isGoogle)
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
              child: Row(
                children: [
                  const Icon(Symbols.lock, size: 18, color: AppColors.textSecondary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user?.email ?? '', style: AppTypography.bodyLg),
                        Text(
                          'Managed by your Google account.',
                          style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else ...[
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'We’ll email a confirmation link to the new address. Your email changes once you open it.',
              style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
            ),
            if (_emailError != null) ...[const SizedBox(height: AppSpacing.sm), FormErrorText(_emailError!)],
            if (_emailSentTo != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Symbols.mark_email_read, size: 18, color: AppColors.success),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Check $_emailSentTo for the confirmation link.',
                      style: AppTypography.bodyMd.copyWith(color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: emailChanged && !_emailBusy ? _changeEmail : null,
              child: _emailBusy
                  ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Send confirmation link'),
            ),
          ],
        ],
      ),
    );
  }
}
