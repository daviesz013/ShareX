# Code signing policy

ShareX does **not** have a code signing setup yet. The upstream project (LocalSend) uses SignPath.io through its own
GitHub organization; that arrangement does not carry over to ShareX and must not be claimed for ShareX builds.

Until ShareX has its own signing identity, release binaries are unsigned. The release workflows under `.github/workflows/`
still contain the upstream signing steps; they are inert without the upstream secrets and should be adapted or removed
when signing is set up.

Original text (upstream LocalSend): <https://github.com/localsend/localsend/blob/main/CODE_SIGNING.md>
