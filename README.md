# migrate-to-texposit

Move your [Overleaf](https://overleaf.com) projects into [TeXposit](https://texposit.com), a collaborative LaTeX editor, in one run. Downloading and re-uploading projects one zip at a time is tedious, so this script lists your Overleaf account, lets you pick, and does the copying for you.

## What you get

- All of your projects, or just the ones you choose
- Each project's files, copied into a new TeXposit project with the same name
- `overleaf_comments.txt` in each one: comment threads with file, position, status and authors
- `overleaf_info.txt` in each one: Overleaf project ID, owner, last update and import time
- A summary at the end that names any project that failed, so you can run it again for just those

It is a one-time copy, not a sync. Every run creates **new** projects in TeXposit, and your Overleaf projects are left as they are.

## Requirements

`bash`, `node` (for `npx`), `jq`, `zip` and `curl`, plus a TeXposit account and an Overleaf account.

## Quick start

```sh
bash <(curl -sSL https://raw.githubusercontent.com/orient-labs/migrate-to-texposit/main/migrate-to-texposit.sh)
```

On the first run it connects both sides:

- **TeXposit**: the script registers itself, opens `/integrations/authorize` in your browser for you to approve, and asks you to paste back the token it shows. It is cached in `~/.config/migrate-to-texposit/token`.
- **Overleaf**: paste the value of your `overleaf_session2` cookie (browser DevTools, under Application or Storage, then Cookies). It is cached in `~/.config/migrate-to-texposit/overleaf_session`.

Then choose what to import:

```
Your Overleaf projects:
  a) All
  n) None
  1) Thesis
  2) Conference paper

Select which to import (a, n, or comma-separated numbers like 1,3,4):
```

## How it works

[`migrate-to-texposit.sh`](migrate-to-texposit.sh) uses [`olcli`](https://github.com/aloth/olcli) through `npx` to list your Overleaf projects and download each selected one as a zip. It adds the two text files to the zip and uploads it to TeXposit's import API.

You can set `TEXPOSIT_TOKEN`, `OVERLEAF_SESSION` or `TEXPOSIT_SERVER_URL` in the environment to skip the prompts or to target another TeXposit server.

### License

MIT, see [LICENSE](LICENSE).

**Community:** [Discord](https://discord.gg/fxxFGV2YuM) · [X](https://x.com/orient_labs) · [X 日本語](https://x.com/orient_labs_jp) · [Bluesky](https://bsky.app/profile/orientlabs.bsky.social) · [LinkedIn](https://www.linkedin.com/company/orientlabs/) · [GitHub](https://github.com/orient-labs) · [Zenn](https://zenn.dev/orient)
