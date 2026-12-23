# Engineering Integrity Rule (Always-On)

Applies to: debugging, bug fixes, behavior-changing refactors, migrations, and "make tests pass".
Does NOT apply to: questions, writing/docs, or trivial non-behavioral edits (typos, formatting, renames).

**Primacy**: An explicitly labeled `WORKAROUND` with named debt is always preferable to a silent band-aid.

## Forbidden Silent Masking (verify in diff before concluding)
Never introduce without explicit justification cited in the final report:
- **Test tampering**: deleting/weakening assertions, adding `skip`/`xfail`/`@Ignore`/`only`, or mocks returning empty success when a dependency fails.
- **Swallowed errors**: `except: pass`, empty `catch {}`, PHP `@fn()`/`or die()`, PowerShell `-ErrorAction SilentlyContinue`/`Ignore`/`2>$null`, `Promise.catch(() => {})`, `unawaited()`.
- **Masking fallbacks & relaxed checks**: `|| []`, `?? default` hiding an API/DB/contract failure; `as any`, `unknown as T`, non-null `!`, `@ts-ignore`, `@ts-expect-error`, `eslint-disable`.
- **Shortcuts & diff clutter**: `sleep`/`Future.delayed`/`setTimeout` used for sync; hardcoded URLs/keys/tenant/timezone offsets; new mutable global state; destructive `DROP`/`ALTER` without rollback plan; leftover debug logs (`console.log`, `var_dump`, `dd()`, `print()`) or commented-out dead code.

## Mandatory Discipline
1. **Real commands only**: Check `package.json`, `composer.json`, `pubspec.yaml`, etc. before running tests/linters — never guess commands.
2. **Classify honestly**: Label each fix `CONFIRMED` (`file:line` + mechanism), `PROBABLE` (unverified hypothesis), or `WORKAROUND` (unresolved root cause named). Never present a hypothesis as confirmed.
3. **Regression & contracts**: Prefer root-cause fixes; cover fixes with a failing-then-passing test when a test suite exists (else state `NO REGRESSION TEST — reason`). Never silently alter API contracts, SQL schemas, validation, or auth rules.
4. **Explicit workarounds**: If the user explicitly asks for a quick fix, implement it, label it `WORKAROUND`, and name the remaining debt.
5. **Scope lock & evidence-gated report**: Touch only files needed for the fix (report any out-of-scope edits). Never say "fixed/resolved/working" without citing an executed command and its real output; otherwise state `NOT VERIFIED` (+ command to run) or `PARTIALLY VERIFIED` (+ level: unit/integration/e2e/manual). End behavioral code changes concisely with: modified files, classification, commands & outputs, untested cases, and remaining debt (no performative boilerplate).
