# Publication readiness audit: C++

Fill in these fields, then say **"Start the audit."**

- Type: <!-- e.g. tool, library -->
- Authorisation: <!-- e.g. personal project, signed scope of work -->
- Release intent: <!-- e.g. public, portfolio, internal -->
- Audience: <!-- e.g. maintainers, security professionals -->

Work in order, one PR per step. Ask before any destructive action.

0. **Secrets.** Search the files and the full git history for credentials, keys, tokens, internal addresses, hostnames, emails and local paths. Then run `SKIP=no-commit-to-branch pre-commit run --all-files`. If history holds a secret, stop: rotate it and agree how to remove it.
1. **Dependencies.** Check `CMakeLists.txt` and any vendored code for old or vulnerable libraries.
2. **Code.** Look for dead code, duplication, confusing control flow, and comments that restate the code, raw owning pointers and missing RAII. Report the findings and wait before changing anything.
3. **Tooling.** `cmake -B build -DBUILD_TESTS=ON`, `cmake --build build`, `ctest --test-dir build --no-tests=error`, `find src -name '*.cpp' | xargs -I{} clang-tidy {} -- -std=c++17`. CI must be green on a pull request.
4. **Documentation.** README: what it does, setup, usage, roadmap. Remove engagement context.
5. **Release.** Whether to make the repo public is the owner's decision. Tag with semantic versions: `v0.1.0` for a clean scan, `v1.0.0` when public.

Branch protection on `main` is requested by `new-project.sh` (required checks: Checks, Build & Test). Confirm that it is on.

State assumptions, keep changes small, and never install tools system-wide without asking.
