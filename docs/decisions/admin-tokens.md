# 01.8.2 Admin Token Reconciliation (D-34)

> Rescued from the retired GSD `.planning/` directory (removed in `chore/remove-gsd`). Paths under
> `.planning/` cited below are historical and no longer exist in the repo.

> This table is what every later admin UI slice reads from for colour tokens — sketch CSS is
> never transcribed on trust. Values below are either the shipped `assets/css/app.css` token
> verbatim, a measured mapping onto a shipped token, or an explicit, measured new value. Where a
> sketch invented a property this reconciliation discards, the row says so and names why.

## Method

Every `--*` custom property declared inside the 20 in-scope admin sketch `<style>` blocks
(059–065, 069, 070, 071, 072–080 — 066/067/068 excluded, superseded per `01.8.2-CONTEXT.md`
D-08/D-22) plus the shared `.claude/skills/sketch-findings-pukllay_club/sources/themes/default.css` it all imports, extracted via:

```
grep -oE -- '--[a-zA-Z0-9-]+\s*:' <sketch>/index.html
```

...then diffed against `assets/css/app.css`'s two `@plugin "daisyui/packages/bundle/daisyui-theme"`
blocks (lines ~356–464) by resolving each side to its concrete hex and comparing. `default.css`'s
own header comment already carries a verified upstream-mapping table (app.css daisyUI variable ->
sketch variable) reused here rather than re-derived from scratch — its own hexes were spot-checked
against the live `app.css` values read directly (not trusted from the comment).

## Fate legend

- **ALREADY REAL** — the sketch property has the *same name* and the *same resolved value* as a
  shipped `app.css` token in both themes. Use the shipped token verbatim; nothing to land.
- **LAND** — genuinely new: no shipped token, under any name, carries this value. Gets a real
  admin-scoped semantic token in Task 2 (`assets/css/admin/tokens.css`).
- **MAP** — the sketch invented its own property *name*, but the resolved *value* already exists
  under a different shipped token name. No new property is landed; admin rules reference the
  shipped token directly (e.g. `var(--color-base-100)`, not a new `--color-bg`).
- **DISCARD** — sketch-local bug or sketch-local convenience alias. Nothing is owed upstream.

## Token table

| sketch property | exists in app.css? | fate | real token / value (dark) | real token / value (light) | note |
|---|---|---|---|---|---|
| `--color-primary` | yes, same name | ALREADY REAL | `var(--pk-ramp-600)` `#7B2DCE` | `var(--pk-ramp-900)` `#3C1269` | Byte-identical name and value; reference `var(--color-primary)` directly, no admin-local copy. |
| `--color-primary-content` | yes, same name | ALREADY REAL | `#FFFFFF` | `#FFFFFF` | Byte-identical name and value in both themes. |
| `--color-secondary` | yes, same name | ALREADY REAL | `#553384` | `#7550AC` | Byte-identical name and value in both themes. |
| `--color-success` | yes, same name | ALREADY REAL | `#5FBE95` | `#3F8F6B` | Byte-identical name and value in both themes. |
| `--color-bg` | value only, as `--color-base-100` | MAP | `var(--color-base-100)` `#2E154E` | `var(--color-base-100)` `#FFFFFF` | Sketch invented the name; resolved value already shipped under `--color-base-100`. |
| `--color-text` | value only, as `--color-base-content` | MAP | `var(--color-base-content)` `var(--pk-ramp-100)` `#F1ECFD` | `var(--color-base-content)` `#231339` | Sketch invented the name; value already shipped under `--color-base-content`. |
| `--color-text-muted` | value only, as `--color-neutral` | MAP | `var(--color-neutral)` `#B8A0E5` | `var(--color-neutral)` `#675C7D` | Sketch invented the name; value already shipped under `--color-neutral`. |
| `--color-danger` | value only, as `--color-error` | MAP | `var(--color-error)` `#E06B90` | `var(--color-error)` `#B23A5C` | Sketch invented the name; value already shipped under `--color-error`. |
| `--color-border` | value only, as `--color-base-300` | MAP | `var(--color-base-300)` `var(--pk-ramp-800)` `#4A187F` | `var(--color-base-300)` `#DED4F3` | Sketch invented the name; value already shipped under `--color-base-300` (the same stop `--color-surface-2` below lands from). No separate `--color-border` property is created — admin rules needing a hairline reference `var(--color-base-300)` directly. |
| `--color-surface` | absent under this name | LAND | `var(--pk-ramp-900)` `#3C1269` (= shipped `--color-base-200` dark) | `var(--pk-ramp-100)` `#F1ECFD` (= shipped `--color-base-200` light) | Genuinely new *admin-scoped* alias name for the shipped `--color-base-200` stop — landed so admin rules can name "surface" semantically without reaching past the daisyUI role name. Task 2 declares `--color-surface: var(--color-base-200);` in both theme blocks. |
| `--color-surface-2` | absent under this name | LAND | `var(--pk-ramp-800)` `#4A187F` (= shipped `--color-base-300` dark) | `#DED4F3` (= shipped `--color-base-300` light) | Same pattern as `--color-surface`, one stop down. Task 2 declares `--color-surface-2: var(--color-base-300);`. This is the D-19o press-state fill. |
| `--val` | absent | LAND | `var(--pk-ramp-400)` `#B896F3` | `var(--pk-ramp-700)` `#6222A6` | **D-33.** See "`--val` contrast" below — resolved stop differs from `--color-primary` in both themes and beats the 4.83:1 dark floor. |
| `--stroke` | absent as a named property (formula only) | LAND | `color-mix(in srgb, var(--color-base-content) 42%, var(--color-base-100))` | `color-mix(in srgb, var(--color-base-content) 58%, var(--color-base-100))` | Sketch's own formula, rewritten onto real shipped token names (`--color-text`/`--color-bg` were sketch aliases for `--color-base-content`/`--color-base-100`) — landed verbatim otherwise, per `admin-button-system.md`'s measured 3.1–4.3:1 ≥3:1 floor for Secundaria/text-field borders. |
| `--color-accent-bg` | never existed upstream | DISCARD | n/a (discarded) | n/a (discarded) | `app.css:3991` already records this exact property as a sketch-local invention with no upstream equivalent — the sketch theme's own bug, not owed anywhere. Confirmed again here: zero occurrences in `app.css`. |
| `--color-accent-text` | never existed upstream | DISCARD | n/a (discarded) | n/a (discarded) | Not a real token. Two call sites need remapping when their owning slices land: (1) the "Sin guardar" dot (`080-admin-guardar-fijo/index.html:913,920`) — resolved below to `--color-warning`, this plan's own remit; (2) `admin-button-system.md`'s dark-mode Principal button substitution (border+label swap from `--color-primary` because `#7B2DCE` on `#2E154E` is 2.33:1, under the 3:1 floor) — **out of scope for this plan** (no button component ships here), flagged for whichever slice implements the A1–A4 button system. |
| `--warn` | value only, as `--color-warning` | MAP | `var(--color-warning)` `#D9A24B` (sketch's own dark hex `#E0A33E` discarded) | `var(--color-warning)` `#B8862F` (sketch's own light hex `#B26B00` discarded) | Sketch's own `--warn` hexes are close but not identical to the shipped warning stop — mapped onto the real `--color-warning` token rather than landing a second, near-duplicate warning colour. |
| `--ter` | value only, derived from other mapped tokens | DISCARD | n/a — reference `var(--color-text-muted)`/`var(--color-neutral)` directly | n/a — reference `var(--color-secondary)` directly | Sketch-local alias with no independent value of its own (it is defined as `var(--color-secondary)` light / `var(--color-text-muted)` dark). Nothing to land; callers use the real mapped token. |
| `--band` | n/a (layout constant) | DISCARD | n/a (discarded) | n/a (discarded) | Sketch-local vertical-rhythm measurement for one heading's cap-height breathing room (071's `.lhead`), not a colour token. Real implementation uses ordinary Tailwind spacing utilities. |
| `--bandp` | n/a (layout constant) | DISCARD | n/a (discarded) | n/a (discarded) | Same as `--band` — a measured padding constant local to one sketch's heading rhythm. |
| `--bar` | n/a (layout constant) | DISCARD | n/a (discarded) | n/a (discarded) | Sketch-local pinned-tier height switch (44px title bar vs 60px sticky search, 071's `.device`), a device-frame layout concern, not a colour/token concern. |
| `--cap` | n/a (layout constant) | DISCARD | n/a (discarded) | n/a (discarded) | Cap-height measurement constant local to 071's heading rhythm work. |
| `--efade` | n/a (layout constant) | DISCARD | n/a (discarded) | n/a (discarded) | Sketch-local edge-fade sizing constant for a rail/estante layout, not a colour token. |
| `--egap` | n/a (layout constant) | DISCARD | n/a (discarded) | n/a (discarded) | Sketch-local gap constant, layout only. |
| `--egut` | n/a (layout constant) | DISCARD | n/a (discarded) | n/a (discarded) | Sketch-local gutter constant, layout only. |
| `--etile` | n/a (layout constant) | DISCARD | n/a (discarded) | n/a (discarded) | Sketch-local tile-size constant (estante rail cover sizing), layout only. |
| `--gut` | n/a (layout constant) | DISCARD | n/a (discarded) | n/a (discarded) | Sketch-local gutter constant, layout only — distinct from the app's own `--pk-gutter` (public catalogue), never referenced by the admin sketches. |
| `--h` | n/a (per-row inline hue) | DISCARD | n/a (discarded) | n/a (discarded) | Per-row inline custom property carrying a hash-derived hue for a fallback avatar initial (071's cover-fallback), not a design token — generated at render time, not declared in a theme block. |
| `--pt` | n/a (layout constant) | DISCARD | n/a (discarded) | n/a (discarded) | Sketch-local top-padding constant for one heading state, layout only. |

Row count check: 24 distinct properties (25 lines above minus the header) diffed, all four fates
represented.

## `--val` contrast (D-33)

`--color-primary` resolves to `var(--pk-ramp-600)` (`#7B2DCE`) in dark and `var(--pk-ramp-900)`
(`#3C1269`) in light. `--val` must land on a *different* ramp stop in each theme and must beat
**4.83:1** in dark against the admin page ground (`--color-base-100`).

Measured (WCAG relative-luminance contrast, `--color-base-100` as ground):

| theme | stop chosen | hex | vs. `--color-base-100` | vs. `--color-primary`'s own stop | passes 4.83:1? |
|---|---|---|---|---|---|
| dark | `--pk-ramp-400` | `#B896F3` | `#2E154E` -> **6.52:1** | `--pk-ramp-600` (different stop) | yes — 6.52 ≥ **4.83** |
| light | `--pk-ramp-700` | `#6222A6` | `#FFFFFF` -> 9.14:1 (not the required floor, recorded for completeness) | `--pk-ramp-900` (different stop) | n/a (floor is dark-only per D-33) |

`--pk-ramp-400` in dark also clears 5.86:1 against `--color-surface` (`var(--pk-ramp-900)`) and
5.03:1 against `--color-surface-2` (`var(--pk-ramp-800)`), so the floor holds regardless of which
surface a `--val` row sits on, not only the page ground.

## The "Sin guardar" dot colour

The sketches (`080-admin-guardar-fijo/index.html:913,920`) paint it with `--color-accent-text`,
which does not exist upstream (see that row's DISCARD note above). Per D-34's own instruction, the
dot resolves to **`--color-warning`**: `#D9A24B` dark / `#B8862F` light — both already shipped,
real `app.css` tokens (lines 388 dark / 452 light).

## D-19o press state (context for Task 2)

Not a custom-property diff (D-19o's rule is behavioural, not a new colour), recorded here because
Task 2 reads this file as its value authority: `-webkit-tap-highlight-color: transparent` once at
`:root`, and every `[data-pk-pressable]` surface's `:active` background is `var(--color-surface-2)`
— the stop this table just landed above.
