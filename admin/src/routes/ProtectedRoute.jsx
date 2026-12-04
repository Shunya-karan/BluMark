import { Navigate, Outlet } from "react-router-dom";
import ChangePasswordPage from "../pages/auth/ChangePasswordPage";
import { useAuth } from "../hooks/useAuth";
export default function ProtectedRoute() {
  const { user, loading } = useAuth();
  if (loading)
    return (
      <div className="grid min-h-screen place-items-center text-emerald-700"><div role="status"><img src="/images/logo.png" className="mx-auto h-12" alt="" />Loading BluMark…</div></div>
    );
  if (!user) return <Navigate to="/login" replace />;
  return user.mustChangePassword ? <ChangePasswordPage /> : <Outlet />;
}
