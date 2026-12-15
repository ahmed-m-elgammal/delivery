/** @type {import('next').NextConfig} */
const nextConfig = {
  // Static export (docs/tech-stack-v1.1.md, tasks.md 3.1): Cloudflare Pages serves the build.
  output: 'export',
  trailingSlash: true,
  images: { unoptimized: true },
  reactStrictMode: true,
  // The dev overlay badge has no place in a screenshot of the product.
  devIndicators: false,
};

export default nextConfig;
