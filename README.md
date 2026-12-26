# hunch

Save an idea from the terminal before it slips away.

```sh
hunch "Why retries lie in distributed systems"
```

Each idea becomes an issue in a GitHub repo you choose. Keep that repo private and your ideas stay private, backed up, and readable from any browser.

## Install

```sh
brew install vmsh-mount/tap/hunch
```

Without Homebrew, download the script. It needs only `bash`, `curl` and `perl`, which every Mac and most Linux machines have:

```sh
mkdir -p ~/.local/bin
curl -fsSL https://raw.githubusercontent.com/vmsh-mount/hunch/main/bin/hunch -o ~/.local/bin/hunch
chmod +x ~/.local/bin/hunch
```

If `hunch` isn't found afterwards, add `export PATH="$HOME/.local/bin:$PATH"` to your `~/.zshrc` or `~/.bashrc`.

## Set up

1. **Sign in.** If you use the [GitHub CLI](https://cli.github.com), `gh auth login` is all you need. Otherwise, see [Without the GitHub CLI](#without-the-github-cli).
2. **Choose a repo.** Any repo you can write to works. To make a new private one: `gh repo create ideas --private`.

```sh
hunch setup your-name/ideas
```

Hunch warns you first if the repo is public.

## Use

| Command | What it does |
|---|---|
| `hunch "Title"` | Save an idea |
| `hunch "Title" "Notes"` | Save an idea with notes |
| `hunch add` | Write a new idea in your editor |
| `hunch note 4 "More"` | Add to an idea's notes, keeping what's there |
| `hunch note 4` | Write the addition in your editor |
| `hunch list` | List what you've saved |
| `hunch list --dropped` | List what you've dropped |
| `hunch show 4` | Read one in full |
| `hunch edit 4` | Edit it in your editor: the first line is the title, the rest is notes |
| `hunch edit 4 "Title"` | Change only the title |
| `hunch edit 4 "Title" "Notes"` | Replace the title and notes |
| `hunch drop 4` | Remove it from the list |
| `hunch restore 4` | Bring it back |
| `hunch help` | Show all of these |

- **One-word ideas** need `hunch add "Teapots"`, so that a typo like `hunch lst` isn't saved as an idea.
- **The editor** is nano unless you choose another (see [Settings](#settings)). In nano, save with Ctrl+O then Enter, and exit with Ctrl+X.
- **Dropping** closes the issue, so nothing is lost. To erase one for good, delete the issue on GitHub.
- **New ideas** can take a few seconds to appear in the list.
- **Your other issues are safe.** Hunch labels what it saves `hunch`, and won't show or change anything without that label.

## Without the GitHub CLI

Useful on a machine where you'd rather not sign in fully. Create a [fine-grained token](https://github.com/settings/personal-access-tokens/new) that can reach only your ideas repo, with **Issues: Read and write** and nothing else. Then add it to your `~/.zshrc` or `~/.bashrc`:

```sh
export HUNCH_TOKEN="github_pat_..."
```

## Settings

| Variable | What it does |
|---|---|
| `HUNCH_TOKEN` | GitHub token to use instead of the `gh` sign-in |
| `HUNCH_REPO` | Repo to use instead of the one chosen in setup |
| `HUNCH_API_URL` | API address for GitHub Enterprise, such as `https://github.example.com/api/v3`. Needs `HUNCH_TOKEN` |
| `VISUAL`, `EDITOR` | Editor to use, such as `code --wait`. Without one, it uses nano |

The chosen repo is stored in `~/.config/hunch/config`.

## Develop

`tests/run.sh` runs everything against a local stand-in for GitHub, so it needs no account or network. It needs Python 3.

## Licence

[MIT](LICENSE)
