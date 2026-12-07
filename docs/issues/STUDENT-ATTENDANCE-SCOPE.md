# Student attendance query correction

The student service omitted `studentId` and `institutionId` from the context passed to attendance queries. Prisma omitted the undefined filters, allowing unrelated session rosters and attendance records to affect a student's dashboard, summary, history, calendar and subject statistics.

The service now supplies the authenticated student's identity and institution. The repository rejects missing identity before reading sessions or expiring overdue sessions. Existing roster capture, enrollment eligibility, completed/expired session rules and percentage calculations are preserved. A new student with no eligible sessions receives zero sessions and 0% attendance. Present, late and excused records continue to count as attended.

Regression tests cover new students, separate accounts, all student attendance service paths, repository scoping, missing identity and status calculations. These tests use mocks and do not modify a database.

Deploy the backend change and refresh the Student app to obtain corrected results. No database migration or historical attendance rewrite is required.
