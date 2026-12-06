import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/student_theme.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';
import '../widgets/profile_information_card.dart';

class EditStudentProfileScreen extends ConsumerStatefulWidget {
  const EditStudentProfileScreen({super.key});

  @override
  ConsumerState<EditStudentProfileScreen> createState() =>
      _EditStudentProfileScreenState();
}

class _EditStudentProfileScreenState
    extends ConsumerState<EditStudentProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  bool _isLoading = false;
  bool _seeded = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _phoneController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _seedFields(Map<String, dynamic> data) {
    if (_seeded) return;
    _seeded = true;
    final user = ref.read(authProvider).user;
    _nameController.text = studentString(
      data['fullName'],
      user?.fullName ?? '',
    );
    _phoneController.text = studentString(data['phone']);
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate() || _isLoading) return;

    setState(() => _isLoading = true);

    try {
      final repository = ref.read(studentRepositoryProvider);
      await repository.updateProfile(
        fullName: _nameController.text.trim(),
        phone: _phoneController.text.trim().isNotEmpty
            ? _phoneController.text.trim()
            : null,
      );

      ref.invalidate(profileProvider);
      ref.invalidate(studentDashboardProvider);

      if (mounted) {
        Navigator.of(context).pop();
        showStudentSnackBar(
          context,
          message: 'Profile updated successfully.',
          isSuccess: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showStudentSnackBar(
          context,
          message: studentFriendlyError(
            e,
            'Could not update your profile. Please try again.',
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final user = ref.watch(authProvider).user;
    final palette = StudentPalette.of(context);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Edit profile'),
      ),
      body: profileAsync.when(
        data: (data) {
          _seedFields(data);
          final institution = studentMap(data['institution']);
          final enrollments = studentMaps(data['enrollments']);
          final schoolClass = enrollments.isEmpty
              ? <String, dynamic>{}
              : studentMap(enrollments.first['schoolClass']);

          final email = studentString(data['email'], user?.email ?? '—');
          final studentNo = studentString(
            data['studentNumber'],
            'Not available',
          );
          final instName = studentDisplayName(
            studentString(institution['name'], 'Not available'),
          );
          final className = studentDisplayName(
            studentString(schoolClass['name'], 'Not enrolled'),
          );

          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const StudentSectionTitle(
                      title: 'Personal details',
                      subtitle: 'Changes update your student profile',
                    ),
                    StudentSurfaceCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _nameController,
                            enabled: !_isLoading,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Full name',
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
                              labelText: 'Phone number',
                              prefixIcon: Icon(Icons.phone_outlined),
                              hintText: 'Optional contact number',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    const StudentSectionTitle(
                      title: 'Institution & enrollment',
                      subtitle: 'Managed by your institution administrator',
                    ),
                    ProfileInformationCard(
                      items: [
                        ProfileInfoItem(
                          icon: Icons.mail_outline_rounded,
                          label: 'Email address',
                          value: email,
                        ),
                        ProfileInfoItem(
                          icon: Icons.badge_outlined,
                          label: 'Student number',
                          value: studentNo,
                        ),
                        ProfileInfoItem(
                          icon: Icons.account_balance_outlined,
                          label: 'Institution',
                          value: instName,
                        ),
                        ProfileInfoItem(
                          icon: Icons.class_outlined,
                          label: 'Class',
                          value: className,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _isLoading ? null : _saveProfile,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(double.infinity, 52),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.4,
                              ),
                            )
                          : const Text('Save changes'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        loading: () => const StudentListSkeleton(itemCount: 4),
        error: (error, _) => StudentErrorRetry(
          message: studentFriendlyError(error),
          onRetry: () async => ref.invalidate(profileProvider),
        ),
      ),
    );
  }
}
