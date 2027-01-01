#!/bin/bash
# Pre-push gate: runs the commands CI runs (read from .github/workflows/ci.yml) before you push.
# Skips (and names) install lines, steps with an if: condition or a ${{ }} expression, and steps needing gh, sudo
# or apt-get. Everything else runs on your machine: an unguarded `terraform apply` or publish step would still run.
# A missing local tool is a warning, a failing step blocks.
# Full-featured version (version parity, auto-fix, --sync): the ci-local skill, https://github.com/incendiary/grimoire
# Usage: bash pre-push-validation.sh [--install-hook]
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

if [ "${1:-}" = "--install-hook" ]; then
  hook="$(git rev-parse --git-path hooks/pre-push)"
  mkdir -p "$(dirname "$hook")"
  if [ -f "$hook" ] && ! grep -q "pre-push-validation" "$hook"; then mv "$hook" "$hook.prev"; fi
  cat > "$hook" <<'HOOK'
#!/bin/bash
# pre-push-validation: runs any previous hook first, then the CI-derived checks
prev="$(dirname "$0")/pre-push.prev"
if [ -x "$prev" ]; then "$prev" "$@" || exit $?; fi
exec bash "$(git rev-parse --show-toplevel)/pre-push-validation.sh"
HOOK
  chmod +x "$hook"
  echo "pre-push hook installed: $hook (bypass once with git push --no-verify)"
  exit 0
fi

python3 - <<'PY'
import os, re, subprocess, sys
try:
    import yaml
except ImportError:
    print("WARNING: PyYAML missing: pip install pyyaml (inside your venv). Push not gated.")
    sys.exit(0)
skip_step = re.compile(r"\bgh |\bsudo |\bapt-get\b")
# a line that only installs: nothing chained, piped or continued after it
install = re.compile(r"^\s*((python3? -m )?pip install|npm (ci|install)|dotnet restore)\b[^;&|\\]*$")
workflow = yaml.safe_load(open(".github/workflows/ci.yml"))
ran = 0
for job in workflow["jobs"].values():
    for step in job.get("steps", []):
        run = step.get("run")
        if not run:
            continue
        name = "%s / %s" % (job.get("name", "job"), step.get("name", run.splitlines()[0][:60]))
        reason = None
        if "if" in job or "if" in step:
            reason = "has an if: condition"
        elif "${{" in str([workflow.get("env"), job.get("env"), job.get("defaults"), step]):
            reason = "uses a ${{ }} expression"
        elif skip_step.search(run):
            reason = "needs gh, sudo or apt-get"
        if reason:
            print("--> skipped, %s: %s" % (reason, name))
            continue
        lines = []
        for line in run.splitlines():
            if install.match(line):
                print("--> skipped, install line: %s" % line.strip())
            else:
                lines.append(line)
        script = "\n".join(lines)
        if not script.strip():
            continue
        cwd = step.get("working-directory")
        for scope in (job, workflow):
            cwd = cwd or scope.get("defaults", {}).get("run", {}).get("working-directory")
        print("==> %s" % name, flush=True)
        rc = subprocess.run(["bash", "-e", "-c", script], cwd=cwd).returncode
        if rc == 127 and not os.environ.get("CI"):
            print("    skipped: tool not installed locally")
            continue
        elif rc:
            sys.exit("FAILED (exit %d): fix before pushing, or git push --no-verify" % rc)
        ran += 1
print("%d CI step(s) passed locally. CI-only steps (secret scanners, installs) are not covered." % ran)
PY
