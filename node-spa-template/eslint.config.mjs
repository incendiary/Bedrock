// Server code. The client has its own config, used by `npm run lint -w client`.
import js from '@eslint/js';

export default [
  js.configs.recommended,
  { languageOptions: { globals: { process: 'readonly', console: 'readonly' } } },
];
