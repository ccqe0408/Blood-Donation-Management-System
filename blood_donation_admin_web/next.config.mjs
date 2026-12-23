import createNextIntlPlugin from "next-intl/plugin";
const withNextIntl = createNextIntlPlugin("./i18n.ts");

/** @type {import('next').NextConfig} */
const nextConfig = {
  reactStrictMode: true,
  output: "export",
  images: { unoptimized: true },
  // `next dev` would otherwise add its own instruction files to the project.
  agentRules: false,
  // Disable webpack disk cache in dev to avoid ArrayBuffer allocation
  // failures on 32-bit Node (win32-ia32). The cache writes large pack
  // files that exceed the 32-bit address space limit.
  webpack: (config, { dev }) => {
    if (dev) {
      config.cache = false;
    }
    return config;
  },
};
export default withNextIntl(nextConfig);
