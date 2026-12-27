# Roost

Roost is the list of **powers** CrowidLinux can install: tools (MCP
servers) an account's agents can use, such as GitHub. A machine fetches
Roost's index every 6 hours, and installs a power from it only with an
administrator's password. Each account's owner still chooses which powers
their agents get, and what those powers may reach.

## What a machine trusts

- **The signature.** `index.toml` is signed with Roost's key (a
  post-quantum minisign key, `roost.pub`). Each CrowidLinux machine has the
  public key built in, and reads nothing from an index whose signature
  doesn't match.
- **The pinned download.** Each power names exactly one file to download,
  and its SHA-256. A machine refuses anything else, so a power runs only
  the program that was reviewed here.
- **Newer only.** Each index has a version that only goes up; a machine
  never goes back to an older one. An index lasts 14 days: after that a
  machine stops installing and updating from it (until a newer one comes),
  but still applies its revocations.
- **Revocation.** A power listed in `revoked.toml` is stopped and removed
  on every machine at its next fetch, for good.

What a signature doesn't promise: that a power's program is free of bugs,
or that its publisher will never change it. That's why each power is
pinned to one reviewed download, and why a power can be revoked.

## What's here

- `powers/<name>/power.toml`: each power, and a `README.md` saying what it
  does and what it asks for
- `revoked.toml`: powers taken off Roost, and why
- `roost.pub`: the public key machines check the index with
- `scripts/check.sh`: checks every power (CI runs it on every pull request)
- `scripts/sign.sh`: signs and publishes the index (Kieran runs it)

## Proposing a power

1. Add `powers/<name>/power.toml`, named like the folder, with a
   `[download]` pinned to one release file and its SHA-256, a
   `publisher`, and a `version`. `powers/github` is a good example.
2. Add `powers/<name>/README.md`: what it does, and why it needs each
   server, folder and secret it asks for.
3. Open a pull request. CI checks it with `crowid roost check`, downloads
   the file to check its SHA-256, and shows exactly what changed.
4. Once it's reviewed and merged, it's published with the next signed
   index.

To try a check yourself: `CROWID=/path/to/crowid scripts/check.sh`.
