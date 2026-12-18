import React from 'react';
import ReactDOM from 'react-dom/client';
import '../shared/theme.css';
import { AuthorApp } from './AuthorApp';

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <AuthorApp />
  </React.StrictMode>
);
