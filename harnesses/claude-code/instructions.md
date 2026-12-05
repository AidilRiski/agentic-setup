# Claude Code Instructions

## Git Commands

Always run `git commit` and `git push` with `dangerouslyDisableSandbox: true`. The sandbox blocks `keyboxd` (GPG) and SSH access to remote repositories. Inside the sandbox, the `git()` wrapper in `~/.zshrc` cannot find the signing key and commits unsigned without an error.
