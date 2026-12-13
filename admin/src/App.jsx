import { Routes, Route } from "react-router-dom";
import HelpPage from "./pages/help/HelpPage";
import ProtectedRoute from "./routes/ProtectedRoute";
import AppLayout from "./components/layout/AppLayout";
import ChangePasswordPage from "./pages/auth/ChangePasswordPage";
import LoginPage from "./pages/auth/LoginPage";
import ResetPasswordPage from "./pages/auth/ResetPasswordPage";
import DashboardPage from "./pages/dashboard/DashboardPage";
import StudentsPage from "./pages/students/StudentsPage";
import TeachersPage from "./pages/teachers/TeachersPage";
import DepartmentsPage from "./pages/departments/DepartmentsPage";
import ClassesPage from "./pages/classes/ClassesPage";
import SubjectsPage from "./pages/subjects/SubjectsPage";
import ParentsPage from "./pages/parents/ParentsPage";
import CoursesPage from "./pages/courses/CoursesPage";
import AttendancePage from "./pages/attendance/AttendancePage";
import TimetablePage from "./pages/timetable/TimetablePage";
import ReportsPage from "./pages/reports/ReportsPage";
import NotificationsPage from "./pages/notifications/NotificationsPage";
import DevicesPage from "./pages/settings/DevicesPage";
import SettingsPage from "./pages/settings/SettingsPage";
import ProfilePage from "./pages/profile/ProfilePage";
import FeesOverviewPage from "./pages/fees/pages/FeesOverviewPage";
import FeeStructuresPage from "./pages/fees/pages/FeeStructuresPage";
import FeeStructureDetailsPage from "./pages/fees/pages/FeeStructureDetailsPage";
import FeeCategoriesPage from "./pages/fees/pages/FeeCategoriesPage";
import StudentFeesPage from "./pages/fees/pages/StudentFeesPage";
import StudentFeeDetailsPage from "./pages/fees/pages/StudentFeeDetailsPage";
import PaymentsPage from "./pages/fees/pages/PaymentsPage";
import OutstandingFeesPage from "./pages/fees/pages/OutstandingFeesPage";
import FeeReceiptsPage from "./pages/fees/pages/FeeReceiptsPage";
import FeeRemindersPage from "./pages/fees/pages/FeeRemindersPage";
import FeeReportsPage from "./pages/fees/pages/FeeReportsPage";

const Page = ({ children }) => <AppLayout>{children}</AppLayout>;

export default function App() {
  return (
    <Routes>
      <Route path="/help" element={<HelpPage />} />
      <Route path="/login" element={<LoginPage />} />
      <Route path="/auth/activate" element={<ResetPasswordPage key="activate" activation />} />
      <Route path="/auth/reset-password" element={<ResetPasswordPage />} />
      <Route element={<ProtectedRoute />}>
        <Route
          path="/fees"
          element={
            <Page>
              <FeesOverviewPage />
            </Page>
          }
        />
        <Route
          path="/fees/structures"
          element={
            <Page>
              <FeeStructuresPage />
            </Page>
          }
        />
        <Route
          path="/fees/structures/:id"
          element={
            <Page>
              <FeeStructureDetailsPage />
            </Page>
          }
        />
        <Route
          path="/fees/categories"
          element={
            <Page>
              <FeeCategoriesPage />
            </Page>
          }
        />
        <Route
          path="/fees/students"
          element={
            <Page>
              <StudentFeesPage />
            </Page>
          }
        />
        <Route
          path="/fees/students/:studentId"
          element={
            <Page>
              <StudentFeeDetailsPage />
            </Page>
          }
        />
        <Route
          path="/fees/accounts/:assignmentId"
          element={
            <Page>
              <StudentFeeDetailsPage />
            </Page>
          }
        />
        <Route
          path="/fees/payments"
          element={
            <Page>
              <PaymentsPage />
            </Page>
          }
        />
        <Route
          path="/fees/outstanding"
          element={
            <Page>
              <OutstandingFeesPage />
            </Page>
          }
        />
        <Route
          path="/fees/receipts"
          element={
            <Page>
              <FeeReceiptsPage />
            </Page>
          }
        />
        <Route
          path="/fees/reminders"
          element={
            <Page>
              <FeeRemindersPage />
            </Page>
          }
        />
        <Route
          path="/fees/reports"
          element={
            <Page>
              <FeeReportsPage />
            </Page>
          }
        />
        <Route path="/change-password" element={<ChangePasswordPage />} />
        <Route
          path="/"
          element={
            <Page>
              <DashboardPage />
            </Page>
          }
        />
        <Route
          path="/students"
          element={
            <Page>
              <StudentsPage />
            </Page>
          }
        />
        <Route
          path="/teachers"
          element={
            <Page>
              <TeachersPage />
            </Page>
          }
        />
        <Route
          path="/parents"
          element={
            <Page>
              <ParentsPage />
            </Page>
          }
        />
        <Route
          path="/departments"
          element={
            <Page>
              <DepartmentsPage />
            </Page>
          }
        />
        <Route
          path="/courses"
          element={
            <Page>
              <CoursesPage />
            </Page>
          }
        />
        <Route
          path="/classes"
          element={
            <Page>
              <ClassesPage />
            </Page>
          }
        />
        <Route
          path="/subjects"
          element={
            <Page>
              <SubjectsPage />
            </Page>
          }
        />
        <Route
          path="/attendance"
          element={
            <Page>
              <AttendancePage />
            </Page>
          }
        />
        <Route
          path="/timetable"
          element={
            <Page>
              <TimetablePage />
            </Page>
          }
        />
        <Route
          path="/reports"
          element={
            <Page>
              <ReportsPage />
            </Page>
          }
        />
        <Route
          path="/notifications"
          element={
            <Page>
              <NotificationsPage />
            </Page>
          }
        />
        <Route
          path="/devices"
          element={
            <Page>
              <DevicesPage />
            </Page>
          }
        />
        <Route
          path="/settings"
          element={
            <Page>
              <SettingsPage />
            </Page>
          }
        />
        <Route
          path="/profile"
          element={
            <Page>
              <ProfilePage />
            </Page>
          }
        />
      </Route>
      <Route path="*" element={<LoginPage />} />
    </Routes>
  );
}
