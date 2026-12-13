import { isIP } from "node:net";

export function readDeployment(env = process.env) {
  const name = env.APP_ENV ?? (env.NODE_ENV === "test" ? "development" : undefined);
  if (!["development", "staging", "production"].includes(name)) {
    throw new Error("Set APP_ENV to development, staging, or production.");
  }
  const requireHttps = env.NODE_ENV === "production" || name !== "development";
  const trustedProxies = env.TRUSTED_PROXY_ADDRESSES?.split(",").map((value) => value.trim()) ?? [];
  for (const address of trustedProxies) {
    const [ip, bits, extra] = address.split("/");
    const family = isIP(ip);
    if (!family || extra !== undefined || (bits !== undefined && (!/^[1-9]\d*$/.test(bits) || Number(bits) > (family === 4 ? 32 : 128)))) {
      throw new Error("TRUSTED_PROXY_ADDRESSES must contain explicit IP addresses or nonzero CIDR ranges.");
    }
  }
  if (requireHttps && !trustedProxies.length) {
    throw new Error("Configure TRUSTED_PROXY_ADDRESSES for the verified deployment proxy chain.");
  }
  return { name, requireHttps, trustedProxies };
}
