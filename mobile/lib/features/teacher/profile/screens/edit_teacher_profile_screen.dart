import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

class EditTeacherProfileScreen extends ConsumerStatefulWidget {
  const EditTeacherProfileScreen({super.key});

  @override
  ConsumerState<EditTeacherProfileScreen> createState() =>
      _EditTeacherProfileScreenState();
}

class _EditTeacherProfileScreenState
    extends ConsumerState<EditTeacherProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _prefilled = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false) || _isLoading) return;
    setState(() => _isLoading = true);

    try {
      await ref.read(teacherRepositoryProvider).updateProfile(
            fullName: _nameController.text.trim(),
            phone: _phoneController.text.trim().isNotEmpty
                ? _phoneController.text.trim()
                : null,
          );

      ref.invalidate(teacherProfileProvider);
      ref.invalidate(teacherDashboardProvider);

      if (!mounted) return;
      showTeacherSnackBar(
        context,
        message: 'Profile updated successfully',
        isSuccess: true,
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: teacherFriendlyError(e, 'Could not update profile.'),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final profileAsync = ref.watch(teacherProfileProvider);
    final user = ref.watch(authProvider).user;

    return TeacherSubpageScaffold(
      title: 'Edit Profile',
      subtitle: 'Update your personal contact details',
      body: profileAsync.when(
        data: (data) {
          final profile = data['profile'] is Map
              ? teacherMap(data['profile'])
              : data;
          final teacherDetails = teacherMap(profile['teacherDetails']);
          final institution = teacherMap(profile['institution']);

          if (!_prefilled) {
            _prefilled = true;
            _nameController.text = teacherString(
              profile['fullName'],
              user?.fullName ?? '',
            );
            _phoneController.text = teacherString(profile['phone']);
          }

          final employeeId = teacherString(
            profile['employeeId'],
            teacherString(teacherDetails['employeeId'], 'Not assigned'),
          );
          final deptObj =
              profile['department'] ?? teacherDetails['department'];
          final departmentName = teacherDisplayName(
            deptObj is Map
                ? teacherString(deptObj['name'], 'Department')
                : teacherString(deptObj, 'Department'),
          );
          final email = teacherString(
            profile['email'],
            user?.email ?? 'Not provided',
          );
          final instName = teacherDisplayName(
            teacherString(institution['name']),
          );

          return Form(
            key: _formKey,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                isCompactPhone(context) ? 14 : 18,
                12,
                isCompactPhone(context) ? 14 : 18,
                32,
              ),
              children: [
                TeacherSurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Personal Details',
                        style: TeacherTypography.sectionHeading.copyWith(
                          fontSize: 16,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _nameController,
                        enabled: !_isLoading,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Full name cannot be empty';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _phoneController,
                        enabled: !_isLoading,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number',
                          prefixIcon: Icon(Icons.phone_outlined),
                          hintText: '+91 9876543210',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TeacherSurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Institution Records (Read-Only)',
                        style: TeacherTypography.sectionHeading.copyWith(
                          fontSize: 16,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _ReadOnlyRow(
                        label: 'Email address',
                        value: email,
                        icon: Icons.email_outlined,
                        palette: palette,
                      ),
                      const SizedBox(height: 10),
                      _ReadOnlyRow(
                        label: 'Employee ID',
                        value: employeeId,
                        icon: Icons.badge_outlined,
                        palette: palette,
                      ),
                      const SizedBox(height: 10),
                      _ReadOnlyRow(
                        label: 'Department',
                        value: departmentName,
                        icon: Icons.domain_outlined,
                        palette: palette,
                      ),
                      if (instName.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _ReadOnlyRow(
                          label: 'Institution',
                          value: instName,
                          icon: Icons.account_balance_outlined,
                          palette: palette,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: _isLoading ? null : _saveProfile,
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : const Text('Save Profile Changes'),
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const TeacherListSkeleton(itemCount: 3),
        error: (error, _) => Padding(
          padding: pageInsets(context),
          child: Center(
            child: TeacherErrorState(
              message: teacherFriendlyError(error, 'Failed to load profile.'),
              onRetry: () => ref.invalidate(teacherProfileProvider),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadOnlyRow extends StatelessWidget {
  const _ReadOnlyRow({
    required this.label,
    required this.value,
    required this.icon,
    required this.palette,
  });

  final String label;
  final String value;
  final IconData icon;
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: palette.field,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: palette.textMuted, size: 19),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TeacherTypography.supporting.copyWith(
                    fontSize: 11.5,
                    color: palette.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TeacherTypography.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.lock_outline_rounded, size: 16, color: palette.textMuted),
        ],
      ),
    );
  }
}
