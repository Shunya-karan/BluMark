# Student attendance insights

The authenticated student insights endpoint is GET /api/v1/student/attendance/insights.
It uses the same eligible-session query and student summary as the dashboard: completed
or expired sessions only, Present/Late/Excused attended, and an eligible unmarked
session counted absent. Reads are scoped to the authenticated institution and student.

The deployment-wide target defaults to 75%; configure
ATTENDANCE_INSIGHT_TARGET_PERCENT (0.01–100), ATTENDANCE_INSIGHT_CRITICAL_GAP
(default 10 percentage points), and ATTENDANCE_INSIGHT_WARNING_MISSES (default 1).
These values are deployment-wide, not per institution or subject.

Subjects below target by the critical gap are Critical; other below-target subjects
are At risk. A subject at or above target is Warning if fewer than the configured
number of additional absences can be taken without crossing the target, otherwise On
track. Subjects with no counted sessions are Insufficient data.

Required consecutive attended sessions: ceil((target * total - attended) / (1 - target)),
clamped to zero. A missed session makes a 100% target unattainable from future
sessions alone. Safe absences are floor(attended / target - total), clamped to zero.
The app shows projections for attending or missing one future session. Projections
assume equal session weights and are not guarantees.

No tables or migrations are introduced. The existing schema does not supply
institution-specific targets, subject-specific policy, lecture/practical types, or a
reliable term-end schedule. Risk-transition notifications, history/trend charts,
and schedule-based achievability are not implemented. Do not interpret timetable
recurrence as a guaranteed future session.
