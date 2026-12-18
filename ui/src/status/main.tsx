import React from 'react';
import ReactDOM from 'react-dom/client';
import '../shared/theme.css';
import { StatusApp } from './StatusApp';

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <StatusApp />
  </React.StrictMode>
);
