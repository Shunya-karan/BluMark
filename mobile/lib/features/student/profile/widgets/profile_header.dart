import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.name,
    this.studentNumber = '',
    this.academicDetails = '',
    this.institutionShortName = '',
    this.avatarUrl,
    this.onEdit,
  });

  final String name;
  final String studentNumber;
  final String academicDetails;
  final String institutionShortName;
  final String? avatarUrl;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();
    final safeInitials = initials.isEmpty ? 'S' : initials;
    final hasImage = avatarUrl != null && avatarUrl!.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: palette.header,
        boxShadow: [
          BoxShadow(
            color: (palette.dark ? Colors.black : const Color(0xff075985))
                .withValues(alpha: palette.dark ? 0.35 : 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x280b1120), Color(0x420b1120)],
                  ),
                ),
              ),
            ),
            Positioned(
              right: -28,
              top: -28,
              child: ExcludeSemantics(
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                      width: 16,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 82,
                    height: 82,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.72),
                        width: 2.2,
                      ),
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                    child: ClipOval(
                      child: hasImage
                          ? Image.network(
                              avatarUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => _AvatarInitials(
                                initials: safeInitials,
                                palette: palette,
                              ),
                            )
                          : _AvatarInitials(
                              initials: safeInitials,
                              palette: palette,
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: StudentTypography.studentName.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  if (studentNumber.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Text(
                        studentNumber,
                        style: StudentTypography.secondaryInfo.copyWith(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                  if (academicDetails.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      academicDetails,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: StudentTypography.secondaryInfo.copyWith(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  if (institutionShortName.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      institutionShortName,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StudentTypography.secondaryInfo.copyWith(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 12,
                      ),
                    ),
                  ],
                  if (onEdit != null) ...[
                    const SizedBox(height: 14),
                    Material(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(99),
                      child: InkWell(
                        onTap: onEdit,
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.28),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.edit_outlined,
                                size: 15,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Edit profile',
                                style: StudentTypography.secondaryInfo.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AvatarInitials extends StatelessWidget {
  const _AvatarInitials({required this.initials, required this.palette});

  final String initials;
  final StudentPalette palette;

  @override
  Widget build(BuildContext context) => Container(
    color: palette.dark ? const Color(0xff1b2d3e) : Colors.white,
    child: Center(
      child: Text(
        initials,
        style: StudentTypography.largePageTitle.copyWith(
          color: palette.primary,
          fontSize: 25,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}
