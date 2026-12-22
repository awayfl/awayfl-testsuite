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
      // the new UI uses React 18, installed as react18 / react-dom18 next to the legacy UI's React 16
      'react-dom/client': 'react-dom18/client',
      'react-dom': 'react-dom18',
      'react/jsx-dev-runtime': 'react18/jsx-dev-runtime',
      'react/jsx-runtime': 'react18/jsx-runtime',
      'react': 'react18',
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
