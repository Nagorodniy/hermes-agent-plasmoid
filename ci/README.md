# Optional GitHub Actions templates

These workflow files are ready to use but are kept outside `.github/workflows/`
in this repository because they were added with a token that lacks the GitHub
`workflow` scope.

To enable CI and automatic releases on tags, copy them into place and push with
a token that has the `workflow` scope (for the `gh` CLI: `gh auth refresh -s workflow`):

```bash
mkdir -p .github/workflows
cp ci/ci.yml ci/release.yml .github/workflows/
git add .github/workflows && git commit -m "ci: enable GitHub Actions" && git push
```

- `ci.yml` — validates the package with `tools/check.py`, checks translations and
  uploads the built `.plasmoid` artifact on pushes to `main` and pull requests.
- `release.yml` — on a `v*` tag, validates, builds the `.plasmoid` and publishes
  a GitHub release with that artifact attached.
