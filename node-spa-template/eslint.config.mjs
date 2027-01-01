// Server code. The client has its own config, used by `npm run lint -w client`.
import js from '@eslint/js';
import globals from 'globals';

export default [
  js.configs.recommended,
  { languageOptions: { globals: globals.node } },
];
