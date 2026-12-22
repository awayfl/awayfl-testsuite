import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import path from 'path';

export default defineConfig({
  root: path.resolve(__dirname, 'author'),
  base: './',
  plugins: [react()],
  publicDir: false,
  resolve: {
    alias: {
      '@shared': path.resolve(__dirname, 'src/shared'),
    },
  },
  build: {
    outDir: path.resolve(__dirname, 'dist-author'),
    emptyOutDir: true,
    sourcemap: false,
  },
  server: {
    port: 5174,
    fs: {
      allow: [path.resolve(__dirname)],
    },
  },
});
