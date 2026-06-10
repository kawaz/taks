# Minimal justfile for the design-seed phase.
# Will be replaced by the canonical kawaz/bump-semver template once
# implementation starts.

set shell := ["bash", "-euo", "pipefail", "-c"]
set positional-arguments

# push to origin/main
push:
    git push origin main
