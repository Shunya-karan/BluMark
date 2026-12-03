import { useCallback, useEffect, useState } from "react";
import { adminService } from "../services/adminService";

export function usePendingDevices() {
  const [state, setState] = useState({ registrations: null, replacements: null, error: false });

  const refresh = useCallback(async () => {
    try {
      const params = { page: 1, limit: 1, status: "PENDING" };
      const [devices, replacements] = await Promise.all([
        adminService.devices.list(params),
        adminService.replacements.list(params),
      ]);
      setState({
        registrations: devices.data.pagination.total,
        replacements: replacements.data.pagination.total,
        error: false,
      });
    } catch {
      setState((current) => ({ ...current, error: true }));
    }
  }, []);

  useEffect(() => {
    refresh();
    const timer = window.setInterval(refresh, 30000);
    const onVisible = () => {
      if (document.visibilityState === "visible") refresh();
    };
    window.addEventListener("bluemark:devices-changed", refresh);
    document.addEventListener("visibilitychange", onVisible);
    return () => {
      window.clearInterval(timer);
      window.removeEventListener("bluemark:devices-changed", refresh);
      document.removeEventListener("visibilitychange", onVisible);
    };
  }, [refresh]);

  return { ...state, refresh };
}
