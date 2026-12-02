import { createContext, useCallback, useEffect, useState } from "react";
import { authService } from "../services/authService";

export const AuthContext = createContext(null);
export function AuthProvider({ children }) {
  const [user, setUser] = useState(null);
  const [loading, setLoading] = useState(true);
  const clear = useCallback(() => {
    setUser(null);
  }, []);
  const signIn = async (credentials) => {
    const r = await authService.login(credentials);
    const session = r.data;
    const profile = session.profile;
    if (profile?.role !== "INSTITUTION_ADMIN") {
      await authService.logout();
      throw new Error("This account is not authorized for the BluMark Admin portal.");
    }
    setUser(profile);
    return profile;
  };
  const signOut = async () => {
    try {
      await authService.logout();
    } catch (error) {
      if (error.response?.status !== 401) throw error;
    }
    clear();
  };
  useEffect(() => {
    sessionStorage.removeItem("bluemark_access_token");
    sessionStorage.removeItem("bluemark_refresh_token");
    let active = true;
    const restore = async () => {
      try {
        const r = await authService.me();
        const current = r.data;
        if (current.role !== "INSTITUTION_ADMIN") throw new Error();
        if (active) setUser(current);
      } catch {
        if (active) clear();
      } finally {
        if (active) setLoading(false);
      }
    };
    restore();
    window.addEventListener("bluemark:unauthorized", clear);
    return () => {
      active = false;
      window.removeEventListener("bluemark:unauthorized", clear);
    };
  }, [clear]);
  return (
    <AuthContext.Provider value={{ user, loading, signIn, signOut, setUser }}>
      {children}
    </AuthContext.Provider>
  );
}
