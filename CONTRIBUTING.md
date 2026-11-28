# Contributing

Thanks for helping improve `blazium-games/scripted_lobby_examples`.

## Pull request flow

1. Branch from `master`. Do not push directly to `master` after the initial setup.
2. Keep every recipe focused, self-contained and compliant with [AGENTS.md](./AGENTS.md):
   - Use only the callbacks, globals and methods declared in [`types/blazium_lobby.d.luau`](./types/blazium_lobby.d.luau). Confirm a new one against the `games_slobby` source, and name the commit in the PR.
   - Never include real keys, secrets, internal hostnames or IP addresses. Use RFC 2606 `.invalid` placeholder hosts (for example `https://api.example.invalid/...`).
   - Give every folder under `examples/` and `base/` a `main.luau`, a `blazium.json` and a short `README.md`.
   - Do not copy Scripted API logic here. Link to <https://github.com/blazium-games/scripted_api_examples> instead.
3. Run the checks before you open a PR:

   ```bash
   pip install -r requirements.txt
   python3 scripts/validate.py      # needs luau-analyze and luau-compile 0.743 on PATH
   python3 scripts/scan_public.py
   ```

4. If a rule or the callback list changes, update `AGENTS.md`, `llms.txt` and the types header together.

## Updating the pinned Luau version

Change `LUAU_VERSION` and `LUAU_UBUNTU_SHA256` in `.github/workflows/ci.yml` together. The version should match the Luau that `games_slobby` vendors. Take the checksum from the downloaded `luau-ubuntu.zip` of that release.

## Updating the pinned engine commit

Re-read the callbacks and methods you rely on at the new commit, fix any change in the types file, the payloads and `AGENTS.md`, and put the new commit in the header of `types/blazium_lobby.d.luau` and in `README.md`.
