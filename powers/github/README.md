# GitHub

GitHub's own MCP server
([github/github-mcp-server](https://github.com/github/github-mcp-server)),
so an account's agents can work with issues, pull requests and code on
GitHub.

**It asks for:**

- **web:** `api.github.com` only: GitHub's API, and nowhere else.
- **folders:** none.
- **secrets:** `GITHUB_PERSONAL_ACCESS_TOKEN`, asked for when it's added
  to an account. Give it the narrowest token that does the job: a
  fine-grained token, for only the repos it needs, read-only if that's
  enough.

**Its download** is the release's `github-mcp-server_Linux_x86_64.tar.gz`,
from `github.com` (which sends it on to
`release-assets.githubusercontent.com`). Only `github-mcp-server` is taken
out of it.

**Updating it:** change `version`, `url` and `sha256` together, to a newer
release. GitHub shows each release file's SHA-256 next to it.
