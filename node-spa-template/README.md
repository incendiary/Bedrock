# REPO_NAME

TODO: Add a one-line description of this project.

---

## Prerequisites

- Node.js ≥ 22.14
- npm ≥ 10
- [pre-commit](https://pre-commit.com/) (`brew install pre-commit`)
- [gitleaks](https://github.com/gitleaks/gitleaks)

---

## Setup

```bash
git clone git@github.com:GITHUB_USER/REPO_NAME.git
cd REPO_NAME
npm install
pre-commit install
npm run dev
```

The Express server runs on `http://localhost:3000`. It listens on this machine only, because `/uploads`
has no sign-in. Add authentication before you set `HOST=0.0.0.0`.
The Vite dev server runs on `http://localhost:5173` and proxies `/api` to the Express server.

---

## Project Structure

```
REPO_NAME/
├── server/
│   ├── src/
│   │   └── index.js     # Express entry point
│   └── package.json
├── client/
│   ├── src/
│   │   ├── main.js      # Vue 3 entry point
│   │   └── App.vue      # Root component
│   ├── index.html
│   ├── vite.config.js
│   └── package.json
├── uploads/             # Uploaded files (gitignored)
└── package.json         # Root workspace manifest
```

---

## Secrets

Values never go in the repo. List each name in `secrets.list`, then:

```bash
./secrets.sh set API_TOKEN      # stores it in the macOS login keychain
./secrets.sh run npm run dev   # runs with every listed name in the environment
```

The environment wins over the keychain. On Linux, export the variables. In CI, run
`gh secret set API_TOKEN` and pass it in `env:` on the one step that needs it.
The keychain does not sync between Macs, so keep a copy in your password manager.

The pre-commit hook blocks plain-text passwords. If a finding is wrong, end the line with a
`gitleaks:allow` or `pragma: allowlist secret` comment, whichever scanner reported it.

---

## Development

| Command | Description |
|---------|-------------|
| `npm run dev` | Start server + client in watch mode |
| `npm run build` | Build Vue SPA to `server/public/` |
| `npm run lint` | Syntax-check the server, then run ESLint across server and client |
| `npm run start` | Start production server (requires `npm run build` first) |

---

## Roadmap

| # | Status | Description |
|---|--------|-------------|
| 1 | ✅ Done | Secret scan (gitleaks + TruffleHog + detect-secrets, pre-commit + CI) |
| 2 | ✅ Done | Dependency audit (npm audit, Dependabot) |
| 3 | ⬜ Todo | Code quality pass (ESLint clean, no dead code) |
| 4 | ✅ Done | Tooling (pre-commit hooks, CI pipeline) |
| 5 | ⬜ Todo | Tests (add unit + integration tests) |
| 6 | ⬜ Todo | Documentation (fill in description + usage above) |
| 7 | ⚠️ Check | Branch protection: force-push blocked and CI checks required, if GitHub accepted it (private repos need a paid plan) |

Status key: ⬜ Todo · 🔄 In Progress · ✅ Done

---

## Releases

| Version | Description |
|---------|-------------|
| v0.1.0  | Initial scaffold |

---

## Authorised use

For authorised use only. It comes without warranty, and you are responsible for how you use it.

---

## License

This project is licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE).
