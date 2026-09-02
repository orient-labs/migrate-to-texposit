# migrate-to-texposit

Copies every project in your [Overleaf](https://overleaf.com) account into
[TeXposit](https://texposit.com). 

Simply open your terminal and run:

```sh
curl -sSL https://raw.githubusercontent.com/orient-labs/migrate-to-texposit/main/migrate-to-texposit.sh | bash
```

Using [`olcli`](https://github.com/aloth/olcli) via `npx` to talk to Overleaf, [`migrate-to-texposit.sh`](migrate-to-texposit.sh) lists every Overleaf project, lets you pick which ones to bring over, downloads each selected one as a zip, and uploads it to
TeXposit. 

Each project's zip also gets two extra files added before upload:
- `overleaf_comments.txt`
- `overleaf_info.txt` (owner, last update, import time)

**First run only**, it connects to both sides:

- **TeXposit**: registers itself, opens `/integrations/authorize` in your browser for you to approve, and asks you to paste back the token it shows. Cached at `~/.config/migrate-to-texposit/token` so you're not asked again.
- **Overleaf**: the script asks you to paste your Overleaf session cookie. Cached at `~/.config/migrate-to-texposit/overleaf_session` — you won't be asked again on later runs.

Each run creates **new** projects in TeXposit! It's a one-time copy, not a sync.

### Requirements

- `node` (for `npx`)
- `jq`
- `zip`
- `curl`

### License

MIT — see [LICENSE](LICENSE).
