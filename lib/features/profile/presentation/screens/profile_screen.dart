import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cached_img.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/presentation/screens/welcome_landing_screen.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../../cart/presentation/widgets/checkout_widgets.dart';
import '../../data/profile_repository.dart';
import 'my_devices_screen.dart';
import 'my_orders_screen.dart';
import 'wishlist_screen.dart';

class ProfileScreen extends StatefulWidget {
  final AuthUser user;
  final bool embeddedInShell;
  final ValueChanged<int>? onTabSelected;

  const ProfileScreen({
    super.key,
    required this.user,
    this.embeddedInShell = false,
    this.onTabSelected,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _notifKey = 'dd_pref_notifications';
  static const _dataSaverKey = 'dd_pref_data_saver';

  late AuthUser _user;
  String _savedMobile = '';
  bool _notificationsEnabled = true;
  bool _dataSaverEnabled = false;
  bool _uploadingAvatar = false;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    _loadPrefs();
    _refreshUser();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final localMob = await ProfileRepository.instance.getLocalMobile(_user.id);
    if (!mounted) return;
    setState(() {
      _notificationsEnabled = prefs.getBool(_notifKey) ?? true;
      _dataSaverEnabled = prefs.getBool(_dataSaverKey) ?? false;
      _savedMobile = localMob;
    });
  }

  Future<void> _refreshUser() async {
    final fresh = await AuthRepository.instance.fetchCurrentUser();
    if (!mounted || fresh == null) return;
    setState(() => _user = fresh);
  }

  Future<void> _toggleNotifications(bool value) async {
    setState(() => _notificationsEnabled = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_notifKey, value);
  }

  Future<void> _toggleDataSaver() async {
    final next = !_dataSaverEnabled;
    setState(() => _dataSaverEnabled = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_dataSaverKey, next);
    if (!mounted) return;
    showAuthSnackBar(
      context,
      next ? 'Data Saver enabled' : 'Data Saver disabled',
      isError: false,
    );
  }

  Future<void> _freeUpSpace() async {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('dd_home_feed_cache_v1');
    if (!mounted) return;
    showAuthSnackBar(context, 'Cached images and feed cleared!', isError: false);
  }

  Future<void> _openEditProfile() async {
    final effectiveMob = (_user.mobile?.trim().isNotEmpty == true)
        ? _user.mobile!.trim()
        : _savedMobile;
    final nameCtrl = TextEditingController(text: _user.name);
    final emailCtrl = TextEditingController(text: _user.email ?? '');
    final mobileCtrl = TextEditingController(text: effectiveMob);

    final updated = await showModalBottomSheet<AuthUser>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            20 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Edit Profile',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              const AuthFieldLabel('Full name'),
              AuthTextField(controller: nameCtrl, hintText: 'Enter your name'),
              const SizedBox(height: 14),
              const AuthFieldLabel('Email'),
              AuthTextField(
                controller: emailCtrl,
                hintText: 'Enter your email',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 14),
              const AuthFieldLabel('Mobile Number'),
              AuthTextField(
                controller: mobileCtrl,
                hintText: '10-digit mobile number',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _openAddresses();
                },
                icon: const Icon(
                  Icons.location_on_outlined,
                  size: 18,
                  color: AppColors.splashOrange,
                ),
                label: const Text(
                  'Manage Saved Addresses (Home / Work / Other)',
                  style: TextStyle(
                    color: AppColors.splashOrange,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44),
                  side: const BorderSide(color: AppColors.splashOrange),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              AuthPrimaryButton(
                label: 'Save Changes',
                onPressed: () async {
                  final rawMob = mobileCtrl.text.replaceAll(RegExp(r'\D'), '');
                  final cleanMob = rawMob.length > 10 && rawMob.startsWith('91')
                      ? rawMob.substring(rawMob.length - 10)
                      : rawMob;
                  if (cleanMob.isNotEmpty &&
                      !RegExp(r'^[6-9]\d{9}$').hasMatch(cleanMob)) {
                    showAuthSnackBar(
                      ctx,
                      'Enter a valid 10-digit Indian mobile number.',
                    );
                    return;
                  }
                  try {
                    final u = await ProfileRepository.instance.updateProfile(
                      name: nameCtrl.text,
                      email: emailCtrl.text,
                      mobile: cleanMob.isNotEmpty ? cleanMob : null,
                    );
                    if (cleanMob.isNotEmpty) {
                      await ProfileRepository.instance
                          .saveLocalMobile(_user.id, cleanMob);
                      if (mounted) {
                        setState(() => _savedMobile = cleanMob);
                      }
                    }
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx, u);
                  } on ApiException catch (e) {
                    if (!ctx.mounted) return;
                    showAuthSnackBar(ctx, e.message);
                  }
                },
              ),
            ],
          ),
        ),
      ),
      ),
    );

    if (updated != null && mounted) {
      setState(() => _user = updated);
      showAuthSnackBar(context, 'Profile updated!', isError: false);
    }
  }

  Future<void> _openChangePassword() async {
    final currCtrl = TextEditingController();
    final newCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            20 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Security — Change Password',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            const AuthFieldLabel('Current password'),
            AuthTextField(
              controller: currCtrl,
              hintText: 'Enter current password',
              isPassword: true,
            ),
            const SizedBox(height: 14),
            const AuthFieldLabel('New password'),
            AuthTextField(
              controller: newCtrl,
              hintText: 'Minimum 6 characters',
              isPassword: true,
            ),
            const SizedBox(height: 20),
            AuthPrimaryButton(
              label: 'Update Password',
              onPressed: () async {
                try {
                  await ProfileRepository.instance.changePassword(
                    currentPassword: currCtrl.text,
                    newPassword: newCtrl.text,
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  if (!mounted) return;
                  showAuthSnackBar(
                    context,
                    'Password updated!',
                    isError: false,
                  );
                } on ApiException catch (e) {
                  if (!ctx.mounted) return;
                  showAuthSnackBar(ctx, e.message);
                }
              },
            ),
          ],
        ),
      ),
      ),
    );
  }

  void _openPolicy(String slug, String fallbackTitle) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FutureBuilder<PolicyDocument>(
        future: ProfileRepository.instance.fetchPolicy(slug),
        builder: (ctx, snap) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    snap.data?.title ?? fallbackTitle,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (snap.connectionState == ConnectionState.waiting)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(
                          color: AppColors.splashOrange,
                        ),
                      ),
                    )
                  else if (snap.hasError)
                    Text(snap.error.toString())
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 380),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: (snap.data?.docs ?? const []).map((d) {
                            final text = d.html
                                .replaceAll(RegExp(r'<br\s*/?>'), '\n')
                                .replaceAll(RegExp(r'</p>'), '\n\n')
                                .replaceAll(RegExp(r'<[^>]+>'), '')
                                .trim();
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                text.isNotEmpty ? text : snap.data!.description,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                  height: 1.5,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openAddresses() {
    Future<List<Map<String, dynamic>>> addressesFuture =
        ProfileRepository.instance.fetchAddresses();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          void reload() {
            setSheetState(() {
              addressesFuture = ProfileRepository.instance.fetchAddresses();
            });
          }

          return FutureBuilder<List<Map<String, dynamic>>>(
            future: addressesFuture,
            builder: (ctx, snap) {
              final rows = snap.data ?? const [];
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Saved Addresses',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              final saved = await showDeliveryAddressSheet(
                                context: ctx,
                                title: 'Add Address',
                                initialAddress: {
                                  'name': _user.name,
                                  'mobile': (_user.mobile?.isNotEmpty == true)
                                      ? _user.mobile!
                                      : _savedMobile,
                                  'email': _user.email ?? '',
                                },
                                savedAddresses: rows,
                                typeOptions: const ['Home', 'Work', 'Other'],
                                showEmailField: true,
                              );
                              if (saved != null && sheetCtx.mounted) {
                                reload();
                                showAuthSnackBar(
                                  sheetCtx,
                                  'Address saved!',
                                  isError: false,
                                );
                              }
                            },
                            icon: const Icon(
                              Icons.add_rounded,
                              size: 18,
                              color: AppColors.splashOrange,
                            ),
                            label: const Text(
                              'Add Address',
                              style: TextStyle(
                                color: AppColors.splashOrange,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (snap.connectionState == ConnectionState.waiting)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: CircularProgressIndicator(
                              color: AppColors.splashOrange,
                            ),
                          ),
                        )
                      else if (snap.hasError)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Column(
                            children: [
                              Text(
                                snap.error.toString(),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.forgotRed,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton(
                                onPressed: reload,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        )
                      else if (rows.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Text(
                            'No saved addresses found. Tap "Add Address" to save one.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      else
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 340),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: rows.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 14),
                            itemBuilder: (_, idx) {
                              final a = rows[idx];
                              final id = (a['id'] as num?)?.toInt() ?? 0;
                              final typeLabel =
                                  a['type']?.toString().trim() ?? 'Home';
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(
                                  Icons.location_on_outlined,
                                  color: AppColors.splashOrange,
                                ),
                                title: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        a['name']?.toString() ?? '',
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.splashCream,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        typeLabel,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.splashOrange,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Text(
                                  '${a['address'] ?? ''}, ${a['city'] ?? ''} - ${a['pincode'] ?? ''}\nPhone: ${a['mobile'] ?? ''}',
                                ),
                                isThreeLine: true,
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 19,
                                      ),
                                      onPressed: () async {
                                        final updated =
                                            await showDeliveryAddressSheet(
                                          context: ctx,
                                          title: 'Edit Address',
                                          initialAddress: a,
                                          savedAddresses: rows,
                                          typeOptions: const [
                                            'Home',
                                            'Work',
                                            'Other',
                                          ],
                                          showEmailField: true,
                                        );
                                        if (updated != null &&
                                            sheetCtx.mounted) {
                                          reload();
                                        }
                                      },
                                    ),
                                    if (id > 0)
                                      IconButton(
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 19,
                                          color: AppColors.forgotRed,
                                        ),
                                        onPressed: () async {
                                          try {
                                            await ProfileRepository.instance
                                                .deleteAddress(id);
                                            if (!sheetCtx.mounted) return;
                                            reload();
                                          } on ApiException catch (e) {
                                            if (!sheetCtx.mounted) return;
                                            showAuthSnackBar(
                                              sheetCtx,
                                              e.message,
                                            );
                                          }
                                        },
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _openHelpSupport() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FutureBuilder<List<Map<String, dynamic>>>(
        future: ProfileRepository.instance.fetchFaqs(),
        builder: (ctx, snap) {
          final rows = snap.data ?? const [];
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Help & Support (FAQs)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  if (snap.connectionState == ConnectionState.waiting)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(
                          color: AppColors.splashOrange,
                        ),
                      ),
                    )
                  else if (rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'Need help? Contact support@dealdosti.co.in',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 360),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: rows.length,
                        separatorBuilder: (_, _) => const Divider(height: 14),
                        itemBuilder: (_, idx) {
                          final f = rows[idx];
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                f['question']?.toString() ??
                                    f['title']?.toString() ??
                                    '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                f['answer']?.toString() ??
                                    f['description']?.toString() ??
                                    '',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickAndUploadAvatar(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1200,
        imageQuality: 88,
      );
      if (picked == null) return;

      final fileName = picked.name.toLowerCase();
      final validExt = fileName.endsWith('.jpg') ||
          fileName.endsWith('.jpeg') ||
          fileName.endsWith('.png');
      if (!validExt) {
        if (!mounted) return;
        showAuthSnackBar(
          context,
          'Please select a JPG, JPEG, or PNG image.',
        );
        return;
      }

      final bytes = await File(picked.path).length();
      if (bytes > 5 * 1024 * 1024) {
        if (!mounted) return;
        showAuthSnackBar(
          context,
          'Image size must be under 5 MB.',
        );
        return;
      }

      setState(() => _uploadingAvatar = true);
      await ProfileRepository.instance.uploadAvatar(picked.path, picked.name);
      final updated = await AuthRepository.instance.fetchCurrentUser();
      if (!mounted) return;
      setState(() {
        if (updated != null) _user = updated;
        _uploadingAvatar = false;
      });
      showAuthSnackBar(
        context,
        'Profile photo updated!',
        isError: false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      showAuthSnackBar(context, e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      showAuthSnackBar(context, 'Could not upload profile photo.');
    }
  }

  void _openAvatarPicker() {
    if (_uploadingAvatar) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Update Profile Photo',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'JPG, JPEG or PNG — max 5 MB',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: AppColors.splashCream,
                  child: Icon(
                    Icons.photo_library_outlined,
                    color: AppColors.splashOrange,
                  ),
                ),
                title: const Text(
                  'Choose from Gallery',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadAvatar(ImageSource.gallery);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: AppColors.splashCream,
                  child: Icon(
                    Icons.camera_alt_outlined,
                    color: AppColors.splashOrange,
                  ),
                ),
                title: const Text(
                  'Take a Photo',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadAvatar(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openDeleteAccount() async {
    try {
      final status = await ProfileRepository.instance.getDeleteAccountStatus();
      if (!mounted) return;
      final requested = status['requested'] == true;
      final eligibleAt = status['eligible_at']?.toString() ?? '';

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            requested ? 'Account Deletion Pending' : 'Delete Account',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
          ),
          content: Text(
            requested
                ? 'Your account deletion request is pending and eligible after 48 hours${eligibleAt.isNotEmpty ? ' ($eligibleAt)' : ''}. Do you want to cancel this deletion request?'
                : 'Requesting account deletion removes your account after a 48-hour grace period. You can cancel anytime before then.',
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Close'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    requested ? AppColors.splashOrange : AppColors.forgotRed,
                foregroundColor: AppColors.white,
                shape: const StadiumBorder(),
              ),
              child: Text(
                requested ? 'Cancel Deletion Request' : 'Request Delete',
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      final msg = requested
          ? await ProfileRepository.instance.cancelDeleteAccount()
          : await ProfileRepository.instance.requestDeleteAccount();
      if (!mounted) return;
      showAuthSnackBar(context, msg, isError: false);
    } on ApiException catch (e) {
      if (!mounted) return;
      showAuthSnackBar(context, e.message);
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Sign Out',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        content: const Text(
          'Are you sure you want to sign out of your DealDosti account?',
          style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.forgotRed,
              foregroundColor: AppColors.white,
              shape: const StadiumBorder(),
            ),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    await AuthRepository.instance.logout();
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeLandingScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = ApiConfig.resolveImageUrl(_user.image);
    final initial = _user.name.trim().isNotEmpty
        ? _user.name.trim()[0].toUpperCase()
        : 'D';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.splashCream,
        body: Stack(
          children: [
            Container(
              height: 290,
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFB266), AppColors.splashOrange],
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  if (!widget.embeddedInShell)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    const SizedBox(height: 18),
                  GestureDetector(
                    onTap: _openAvatarPicker,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.splashCream,
                            border: Border.all(
                              color: const Color(0xFFD9C55A),
                              width: 2.5,
                            ),
                          ),
                          child: ClipOval(
                            child: _uploadingAvatar
                                ? const Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: AppColors.splashOrange,
                                    ),
                                  )
                                : CachedImg(
                                    url: avatarUrl,
                                    memCacheWidth: 220,
                                    fallback: Center(
                                      child: Text(
                                        initial,
                                        style: const TextStyle(
                                          fontSize: 32,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.splashOrange,
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.splashOrange,
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.camera_alt_rounded,
                              size: 15,
                              color: AppColors.splashOrange,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _user.name,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: AppColors.white,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(22),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 16,
                            offset: const Offset(0, -2),
                          ),
                        ],
                      ),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(18, 20, 18, 110),
                        children: [
                          const _GroupTitle('Account'),
                          _ProfileRow(
                            icon: Icons.person_outline_rounded,
                            label: 'Edit profile',
                            onTap: _openEditProfile,
                          ),
                          _ProfileRow(
                            icon: Icons.shopping_bag_outlined,
                            label: 'My Orders',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const MyOrdersScreen(),
                                ),
                              );
                            },
                          ),
                          _ProfileRow(
                            icon: Icons.favorite_border_rounded,
                            label: 'Wishlist',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const WishlistScreen(),
                                ),
                              );
                            },
                          ),
                          _ProfileRow(
                            icon: Icons.storefront_outlined,
                            label: 'Become a Supplier',
                            onTap: () async {
                              final uri = Uri.parse(
                                'https://dealdosti.co.in/become-a-supplier',
                              );
                              final launched = await launchUrl(
                                uri,
                                mode: LaunchMode.externalApplication,
                              );
                              if (!launched && context.mounted) {
                                showAuthSnackBar(
                                  context,
                                  'Could not open browser.',
                                );
                              }
                            },
                          ),
                          _ProfileRow(
                            icon: Icons.shield_outlined,
                            label: 'Security',
                            onTap: _openChangePassword,
                          ),
                          _ProfileRow(
                            icon: Icons.devices_outlined,
                            label: 'My Devices',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const MyDevicesScreen(),
                                ),
                              );
                            },
                          ),
                          _ProfileSwitchRow(
                            icon: Icons.notifications_none_rounded,
                            label: 'Notifications',
                            value: _notificationsEnabled,
                            onChanged: _toggleNotifications,
                          ),
                          _ProfileRow(
                            icon: Icons.lock_outline_rounded,
                            label: 'Privacy',
                            onTap: () =>
                                _openPolicy('privacy-policy', 'Privacy Policy'),
                          ),
                          const SizedBox(height: 18),
                          const _GroupTitle('Support & About'),
                          _ProfileRow(
                            icon: Icons.location_on_outlined,
                            label: 'Saved Addresses',
                            onTap: _openAddresses,
                          ),
                          _ProfileRow(
                            icon: Icons.help_outline_rounded,
                            label: 'Help & Support',
                            onTap: _openHelpSupport,
                          ),
                          _ProfileRow(
                            icon: Icons.info_outline_rounded,
                            label: 'Terms and Policies',
                            onTap: () =>
                                _openPolicy('return-policy', 'Terms & Policies'),
                          ),
                          const SizedBox(height: 18),
                          const _GroupTitle('Cache & cellular'),
                          _ProfileRow(
                            icon: Icons.delete_outline_rounded,
                            label: 'Free up space',
                            onTap: _freeUpSpace,
                          ),
                          _ProfileRow(
                            icon: Icons.speed_rounded,
                            label: _dataSaverEnabled
                                ? 'Data Saver (On)'
                                : 'Data Saver',
                            onTap: _toggleDataSaver,
                          ),
                          const SizedBox(height: 18),
                          const _GroupTitle('Actions'),
                          _ProfileRow(
                            icon: Icons.block_outlined,
                            label: 'Delete Account',
                            textColor: AppColors.textPrimary,
                            iconColor: AppColors.textSecondary,
                            onTap: _openDeleteAccount,
                          ),
                          _ProfileRow(
                            icon: Icons.logout_rounded,
                            label: 'Sign Out',
                            textColor: AppColors.forgotRed,
                            iconColor: AppColors.forgotRed,
                            onTap: _logout,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (!widget.embeddedInShell)
              Positioned(
                left: 20,
                right: 20,
                bottom: 18,
                child: SafeArea(
                top: false,
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE5CC),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _navCircle(
                          icon: Icons.home_outlined,
                          active: false,
                          onTap: () => Navigator.of(context).pop('home'),
                        ),
                        _navCircle(
                          icon: Icons.grid_view_rounded,
                          active: false,
                          onTap: () => Navigator.of(context).pop('categories'),
                        ),
                        _navCircle(
                          icon: Icons.shopping_bag_outlined,
                          active: false,
                          onTap: () => Navigator.of(context).pop('cart'),
                        ),
                        _navCircle(
                          icon: Icons.person_outline_rounded,
                          active: true,
                          onTap: () {},
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navCircle({
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: active ? AppColors.splashOrange : AppColors.white,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 22,
          color: active ? AppColors.white : AppColors.textPrimary,
        ),
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  final String title;
  const _GroupTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color iconColor;
  final Color textColor;

  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor = const Color(0xFF6B6B6B),
    this.textColor = const Color(0xFF4A4A4A),
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 22, color: iconColor),
            const SizedBox(width: 20),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Color(0xFF4A4A4A),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileSwitchRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ProfileSwitchRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Row(
        children: [
          Icon(icon, size: 22, color: const Color(0xFF6B6B6B)),
          const SizedBox(width: 20),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF4A4A4A),
              ),
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: AppColors.white,
            activeTrackColor: AppColors.splashOrange,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
