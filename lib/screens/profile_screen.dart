
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/notes_provider.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../database/database_helper.dart';
import '../services/firestore_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _authService = AuthService();
  final TextEditingController _nameController = TextEditingController();

  bool _isSaving = false;
  bool _isSendingVerification = false;
  bool _isSendingReset = false;
  bool _isDeletingAccount = false;

  Future<void> _refreshVerificationStatus() async {
    try {
      await _authService.refreshUser();

      if (!mounted) return;

      setState(() {});

      final isVerified =
          _authService.currentUser?.emailVerified ?? false;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVerified
                ? 'Your email is verified!'
                : 'Your email is not verified yet.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not refresh status: $e'),
        ),
      );
    }
  }

  Future<void> _deleteAccount() async {
    final passwordController = TextEditingController();
    final confirmationController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final canDelete =
                passwordController.text.isNotEmpty &&
                confirmationController.text.trim() == 'DELETE';

            return AlertDialog(
              title: const Text('Delete your account?'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'This permanently deletes your cloud notes, '
                      'local notes, pending sync operations, and '
                      'Firebase account. This action cannot be undone.',
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Confirm your password',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                      onChanged: (_) => setDialogState(() {}),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: confirmationController,
                      decoration: const InputDecoration(
                        labelText: 'Type DELETE to confirm',
                      ),
                      onChanged: (_) => setDialogState(() {}),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('CANCEL'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: canDelete
                      ? () => Navigator.pop(dialogContext, true)
                      : null,
                  child: const Text('DELETE ACCOUNT'),
                ),
              ],
            );
          },
        );
      },
    );

    final password = passwordController.text;

    passwordController.dispose();
    confirmationController.dispose();

    if (confirmed != true || !mounted) return;

    final notesProvider = context.read<NotesProvider>();

    setState(() => _isDeletingAccount = true);

    var cloudNotesDeleted = false;
    var localDataCleared = false;

    try {
      // 1. Stop background synchronization.
      await notesProvider.pauseSyncForAccountDeletion();

      // 2. Verify the account password.
      await _authService.reauthenticateWithPassword(password);

      final userId = _authService.currentUser!.uid;

      // 3. Permanently delete cloud notes and deletion markers.
      await FirestoreService().deleteAllNotes(userId);
      cloudNotesDeleted = true;

      // 4. Clear local notes and pending synchronization operations.
      await DatabaseHelper.instance.clearUserData(userId);
      localDataCleared = true;

      // 5. Delete the Firebase account last.
      await _authService.deleteCurrentUser();

      // AuthGate will detect the deleted account and show LoginScreen.
    } catch (e) {
      // If cloud deletion did not complete, restore normal sync.
      // If cloud deletion succeeded but local cleanup failed,
      // keep sync paused to prevent deleted notes being uploaded again.
      if (!cloudNotesDeleted) {
        try {
          await notesProvider.resumeSyncAfterAccountDeletion(
            cloudNotesDeleted: false,
          );
        } catch (syncError) {
          debugPrint('Could not resume synchronization: $syncError');
        }
      } else if (localDataCleared) {
        // Cloud and local cleanup succeeded, but Firebase account
        // deletion failed. Resume with an empty local note list.
        try {
          await notesProvider.resumeSyncAfterAccountDeletion(
            cloudNotesDeleted: true,
          );
        } catch (syncError) {
          debugPrint('Could not resume synchronization: $syncError');
        }
      }

      if (!mounted) return;

      setState(() => _isDeletingAccount = false);

      String message;

      if (!cloudNotesDeleted) {
        message =
            'Account deletion was stopped. Your Firebase account '
            'was not deleted. Details: $e';
      } else if (!localDataCleared) {
        message =
            'Cloud notes were deleted, but local cleanup failed. '
            'Synchronization remains paused. Please retry account '
            'deletion. Details: $e';
      } else {
        message =
            'Your notes were deleted, but your Firebase account '
            'could not be deleted. You can retry. Details: $e';
      }

      _showMessage(message, isError: true);
    }
  }

  @override
  void initState() {
    super.initState();
    _nameController.text =
        _authService.currentUser?.displayName ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Colors.red.shade700 : null,
        ),
      );
  }

  Future<void> _editName(String currentName) async {
    _nameController.text = currentName;

    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Edit display name'),
          content: TextField(
            controller: _nameController,
            autofocus: true,
            maxLength: 40,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Display name',
              hintText: 'Enter your name',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CANCEL'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  _nameController.text.trim(),
                );
              },
              child: const Text('SAVE'),
            ),
          ],
        );
      },
    );

    if (newName == null) return;

    if (newName.isEmpty) {
      _showMessage('Display name cannot be empty.', isError: true);
      return;
    }

    setState(() => _isSaving = true);

    try {
      await _authService.updateDisplayName(newName);
      await _authService.refreshUser();

      if (!mounted) return;

      setState(() {
        _isSaving = false;
        _nameController.text = newName;
      });

      _showMessage('Display name updated successfully.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showMessage(e.toString(), isError: true);
    }
  }

  Future<void> _sendVerification() async {
    setState(() => _isSendingVerification = true);

    try {
      await _authService.sendEmailVerification();

      if (!mounted) return;

      setState(() => _isSendingVerification = false);
      _showMessage('Verification email sent. Check your inbox.');
    } catch (e) {
      if (!mounted) return;

      setState(() => _isSendingVerification = false);
      _showMessage(e.toString(), isError: true);
    }
  }

  Future<void> _sendPasswordReset(String email) async {
    setState(() => _isSendingReset = true);

    try {
      await _authService.resetPassword(email);

      if (!mounted) return;

      setState(() => _isSendingReset = false);
      _showMessage('Password reset email sent to $email.');
    } catch (e) {
      if (!mounted) return;

      setState(() => _isSendingReset = false);
      _showMessage(e.toString(), isError: true);
    }
  }

  String _getInitials(User user) {
    final name = user.displayName?.trim();

    if (name != null && name.isNotEmpty) {
      final parts = name.split(RegExp(r'\s+'));

      if (parts.length > 1) {
        return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
      }

      return name.substring(0, 1).toUpperCase();
    }

    final email = user.email ?? '';
    return email.isNotEmpty ? email[0].toUpperCase() : 'N';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final foreground = theme.colorScheme.onSurface;
    final secondary = theme.colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Profile',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: false,
      ),
      body: StreamBuilder<User?>(
        stream: _authService.userChanges,
        initialData: _authService.currentUser,
        builder: (context, snapshot) {
          final user = snapshot.data;

          if (user == null) {
            return const Center(
              child: Text('No signed-in account found.'),
            );
          }

          final displayName = user.displayName?.trim().isNotEmpty == true
              ? user.displayName!.trim()
              : 'Nexus User';

          final email = user.email ?? 'No email available';

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // PROFILE HEADER
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF24164B),
                      Color(0xFF172D49),
                      Color(0xFF123B49),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: AppTheme.secondary.withValues(alpha: 0.35),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primary.withValues(alpha: 0.16),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      width: 94,
                      height: 94,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [
                            AppTheme.primary,
                            AppTheme.secondary,
                          ],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.65),
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.secondary.withValues(alpha: 0.3),
                            blurRadius: 22,
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _getInitials(user),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      displayName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      email,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: _isSaving ? null : () => _editName(displayName),
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: Text(_isSaving ? 'Saving...' : 'Edit profile'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              _sectionTitle('ACCOUNT INFORMATION', secondary),

              const SizedBox(height: 12),

              _infoTile(
                icon: Icons.person_outline_rounded,
                title: 'Display name',
                subtitle: displayName,
                onTap: () => _editName(displayName),
              ),

              _infoTile(
                icon: Icons.email_outlined,
                title: 'Email address',
                subtitle: email,
                trailing: Icon(
                  user.emailVerified
                      ? Icons.verified_rounded
                      : Icons.info_outline_rounded,
                  color: user.emailVerified
                      ? Colors.green
                      : Colors.orange,
                ),
              ),

              const SizedBox(height: 24),

              _sectionTitle('SECURITY', secondary),
              
              TextButton.icon(
                onPressed: _refreshVerificationStatus,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh verification status'),
              ),
              
              const SizedBox(height: 12),

              if (!user.emailVerified)
                _actionTile(
                  icon: Icons.mark_email_unread_outlined,
                  title: 'Verify email address',
                  subtitle: 'Send a verification link to your inbox',
                  trailing: _isSendingVerification
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  onTap: _isSendingVerification ? null : _sendVerification,
                ),
              
              _actionTile(
                icon: Icons.delete_forever_outlined,
                title: _isDeletingAccount ? 'Deleting account...' : 'Delete account',
                subtitle: 'Permanently remove your account and all its notes',
                trailing: _isDeletingAccount
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                        color: Colors.red.shade700,
                      ),
                onTap: _isDeletingAccount ? null : _deleteAccount,
              ),

              _actionTile(
                icon: Icons.lock_reset_rounded,
                title: 'Reset password',
                subtitle: 'Receive a password reset email',
                trailing: _isSendingReset
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                onTap: _isSendingReset || user.email == null
                    ? null
                    : () => _sendPasswordReset(user.email!),
              ),

              const SizedBox(height: 24),

              _sectionTitle('ACCOUNT STATUS', secondary),

              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: theme.dividerColor.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.cloud_done_outlined,
                      color: AppTheme.secondary,
                      size: 25,
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nexus account',
                            style: TextStyle(
                              color: foreground,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Your account is connected to Firebase.',
                            style: TextStyle(
                              color: secondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.check_circle_rounded,
                      color: Colors.green.shade500,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              Text(
                'NEXUS NOTES V2',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: secondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Your ideas. Your space. Your control.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDark ? secondary : foreground,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 30),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionTitle(String title, Color color) {
    return Text(
      title,
      style: TextStyle(
        color: color,
        fontSize: 11,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _infoTile({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return _profileTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      trailing: trailing,
      onTap: onTap,
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget trailing,
    VoidCallback? onTap,
  }) {
    return _profileTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      trailing: trailing,
      onTap: onTap,
    );
  }


  Widget _profileTile({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.5),
        ),
      ),
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 5,
          ),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: AppTheme.primary),
          ),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              subtitle,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          trailing: trailing,
          onTap: onTap,
        ),
      ),
    );
  }
}
