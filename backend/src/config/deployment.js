import { isIP } from "node:net";

export function readDeployment(env = process.env) {
  const name = env.APP_ENV ?? (env.NODE_ENV === "test" ? "development" : undefined);
  if (!["development", "staging", "production"].includes(name)) {
    throw new Error("Set APP_ENV to development, staging, or production.");
  }
  const renderWeb = env.RENDER === "true" && env.RENDER_SERVICE_TYPE === "web";
  const requireHttps = renderWeb || env.NODE_ENV === "production" || name !== "development";
  const publicIngress = env.RENDER_PUBLIC_INGRESS_ONLY;
  if (publicIngress && !["true", "false"].includes(publicIngress)) {
    throw new Error("RENDER_PUBLIC_INGRESS_ONLY must be true or false.");
  }
  const renderPublicIngress = publicIngress === "true";
  if (renderPublicIngress && !renderWeb) {
    throw new Error("RENDER_PUBLIC_INGRESS_ONLY is supported only on a Render web service.");
  }
  const trustedProxies = env.TRUSTED_PROXY_ADDRESSES?.trim()
    ? env.TRUSTED_PROXY_ADDRESSES.split(",").map((value) => value.trim())
    : [];
  if (renderPublicIngress && trustedProxies.length) {
    throw new Error("Choose either RENDER_PUBLIC_INGRESS_ONLY or TRUSTED_PROXY_ADDRESSES.");
  }
  for (const address of trustedProxies) {
    const [ip, bits, extra] = address.split("/");
    const family = isIP(ip);
    if (!family || extra !== undefined || (bits !== undefined && (!/^[1-9]\d*$/.test(bits) || Number(bits) > (family === 4 ? 32 : 128)))) {
      throw new Error("TRUSTED_PROXY_ADDRESSES must contain explicit IP addresses or nonzero CIDR ranges.");
    }
  }
  if (requireHttps && !trustedProxies.length && !renderPublicIngress) {
    throw new Error(renderWeb
      ? "Set RENDER_PUBLIC_INGRESS_ONLY=true after confirming all application traffic enters through Render public ingress, or configure TRUSTED_PROXY_ADDRESSES."
      : "Configure TRUSTED_PROXY_ADDRESSES for the verified deployment proxy chain.");
  }
  return { name, requireHttps, trustedProxies, renderPublicIngress };
}
