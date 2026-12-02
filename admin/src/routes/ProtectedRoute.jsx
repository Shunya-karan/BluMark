import { Navigate, Outlet } from "react-router-dom";
import ChangePasswordPage from "../pages/auth/ChangePasswordPage";
import { useAuth } from "../hooks/useAuth";
export default function ProtectedRoute() {
  const { user, loading } = useAuth();
  if (loading)
    return (
      <div className="grid min-h-screen place-items-center text-emerald-700">Loading BluMark…</div>
    );
  if (!user) return <Navigate to="/login" replace />;
  return user.mustChangePassword ? <ChangePasswordPage /> : <Outlet />;
}
