# Publication readiness audit: IaC

Fill in these fields, then say **"Start the audit."**

- Type: <!-- e.g. Terraform range, images -->
- Authorisation: <!-- e.g. personal project, signed scope of work -->
- Release intent: <!-- internal only by default -->
- Audience: <!-- e.g. maintainers, security professionals -->

Work in order, one PR per step. Ask before any destructive action. Never apply against an account without separate approval.

0. **Secrets.** Search the files and the full git history for credentials, keys, tokens, internal addresses, hostnames, emails and local paths. Then run `SKIP=no-commit-to-branch pre-commit run --all-files`. If history holds a secret, stop: rotate it and agree how to remove it.
1. **Dependencies.** Pin `required_version`, every provider and every module.
2. **Code.** Check for private subnets only, default-deny security groups, least-privilege egress, no public ingress, project/owner/ttl tags, a teardown path and a cost estimate. Report the findings and wait before changing anything.
3. **Tooling.** `terraform fmt -check -recursive`, `terraform init`, `terraform validate`. Checkov is advisory: seeded weaknesses are expected. CI must be green on a pull request.
4. **Documentation.** README: what it does, setup, usage, roadmap. Remove engagement context.
5. **Release.** Keep the repository private. Never pass `--public`. Tag with semantic versions: `v0.1.0` for a clean scan, `v1.0.0` when public.

Branch protection on `main` is requested by `new-project.sh` (required checks: Checks). Confirm that it is on.

State assumptions, keep changes small, and never install tools system-wide without asking.
