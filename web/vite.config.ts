import { defineConfig, loadEnv } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), 'PATTERN_STUDIO_');
  const target = env.PATTERN_STUDIO_DEV_API || env.PATTERN_STUDIO_API_ORIGIN;
  return {
    plugins: [react()],
    server: {
      port: 5173,
      proxy: target ? {
        '/api/pattern-studio': { target, changeOrigin: true },
      } : undefined,
    },
  };
});
