## Summary

<!-- What this PR adds or changes (new recipe, payload update, type update, fix). -->

## Checklist

- [ ] `python3 scripts/validate.py` passes (Luau 0.743 analyze and compile, schema, hooks, manifests, links, public scan)
- [ ] `python3 scripts/scan_public.py` passes
- [ ] A new recipe has `main.luau`, `blazium.json` and `README.md`
- [ ] Every callback and method used was confirmed against the games_slobby source (name the commit in the PR)
- [ ] No secrets, real keys, internal hostnames or IP literals; placeholder hosts only
- [ ] `AGENTS.md` and `llms.txt` updated if a rule or the callback list changed
