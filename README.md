# secret

A small CLI for one encrypted dotenv vault, `~/.secrets/.env.encrypted`, kept with
[sops](https://github.com/getsops/sops) and encrypted to a Secure Enclave key (`age-plugin-se`).
The first read asks for Touch ID. After that, an in-memory agent answers reads for one hour.

```sh
secret get <key>      # print the value (no trailing newline)
secret set <key>      # read the value from stdin and store it (Touch ID)
secret all            # print every KEY=value line
secret list           # key names only (no decryption, no prompt)
secret status         # "unlocked, <n>s left" or "locked"
secret lock           # forget the cached values now
secret version
```

## Install

```sh
brew install singh-lokendra/tap/secret
```

This installs `sops`, `age` and `age-plugin-se` as dependencies. To run from a checkout instead,
put `bin/` on `PATH`. `bin/secret` finds `libexec/secret-agent` next to it.

## Create the vault

```sh
mkdir -p ~/.secrets
KD="$HOME/Library/Application Support/sops/age"; mkdir -p "$KD"
age-plugin-se keygen --access-control=any-biometry -o "$KD/keys.txt"   # fingerprint only
pub=$(grep 'public key:' "$KD/keys.txt" | awk '{print $4}')
printf 'placeholder=x\n' | sops encrypt --age "$pub" --input-type dotenv --output-type dotenv \
  --filename-override .env /dev/stdin > ~/.secrets/.env.encrypted
```

([sopsy](https://github.com/kigster/sopsy) `init` creates the same layout if you prefer it.)
`keys.txt` holds a handle to the Secure Enclave key, not the key itself. The key never leaves the
Mac, so without a second recipient (a break-glass age key), losing the Mac loses every secret.

Store a value on stdin, never as an argument, so it stays out of shell history and `ps`:

```sh
read -rs 'v?token: ' && printf %s "$v" | secret set my-token; unset v    # zsh
read -rsp 'token: ' v && printf %s "$v" | secret set my-token; unset v   # bash
```

## Caching

Every decryption asks for a fingerprint. To avoid one prompt per read, the first `get` or `all`
decrypts the whole vault once and starts `secret-agent`. The agent keeps the values in memory,
never on disk, and answers on a socket that only your user can open (`~/.secrets/run/agent.sock`,
directory 0700, socket 0600). It exits one hour after unlock, used or not. `secret set` stops it,
so the next read sees the new value.

While unlocked, any process running as your user can read the secrets without a fingerprint, so
run `secret lock` when you step away.

## Environment

| Variable | Default | Effect |
|---|---|---|
| `SECRETS_FILE` | `~/.secrets/.env.encrypted` | Vault path |
| `SOPS_AGE_KEY_FILE` | `~/Library/Application Support/sops/age/keys.txt` | age identity |
| `SECRET_CACHE_TTL` | `3600` | Agent lifetime in seconds, counted from unlock |
| `SECRET_NO_CACHE` | unset | `1` skips the agent; every read decrypts |
| `SECRET_RUN_DIR` | `~/.secrets/run` | Agent socket directory |

## Development

```sh
test/smoke.sh               # throwaway plain age key in a temp dir, no Touch ID
test/smoke.sh "$(which secret)"
```

To release, bump `VERSION` in `bin/secret`, tag `vX.Y.Z`, push the tag, then update `url` and
`sha256` in `Formula/secret.rb` in
[homebrew-tap](https://github.com/singh-lokendra/homebrew-tap).

## License

GPL-3.0. See [LICENSE](LICENSE).
