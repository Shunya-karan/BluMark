import { Navigate, Outlet } from "react-router-dom";
import ChangePasswordPage from "../pages/auth/ChangePasswordPage";
import { useAuth } from "../hooks/useAuth";
import AppLoading from "../components/common/AppLoading";
export default function ProtectedRoute() {
  const { user, loading } = useAuth();
  if (loading)
    return <AppLoading />;
  if (!user) return <Navigate to="/login" replace />;
  return user.mustChangePassword ? <ChangePasswordPage /> : <Outlet />;
}
