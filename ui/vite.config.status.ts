import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import path from 'path';

export default defineConfig({
  root: path.resolve(__dirname, 'status'),
  base: './',
  plugins: [react()],
  publicDir: path.resolve(__dirname, 'public'),
  resolve: {
    alias: {
      '@shared': path.resolve(__dirname, 'src/shared'),
    },
  },
  build: {
    outDir: path.resolve(__dirname, 'dist-status'),
    emptyOutDir: true,
    sourcemap: false,
  },
  server: {
    port: 5173,
    fs: {
      allow: [path.resolve(__dirname)],
    },
  },
});
