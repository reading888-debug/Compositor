# Posted — upstream comment on issue #340

**Status**: ✅ Posted 2026-12-11 13:34 (GMT+8)
**URL**: https://github.com/robbietilton/Compositor/issues/340#issuecomment-7611115204
**Comment ID**: 7611115204

*The text below is the exact comment as published.*

**Suggested title**
`Simplified Chinese localization: resource-only, 522 strings, no Swift changes`

**Body**

---

Dear Robbie,

First, thanks for open-sourcing Compositor — the Photoshop-compatible layer model is what
made it usable for me on day one.

There are two open requests for a Chinese interface (#315, #340). I've put together a
first pass and would like to know whether you'd want it upstream.

**What it is**

A `zh-Hans.lproj/Localizable.strings` covering 522 user-visible strings — menu bar, toolbar,
panel labels, buttons, dialogs and most filter help text.

**Why it's low-cost for you**

Because the UI is SwiftUI, `Text("Layers")` and friends are already `LocalizedStringKey`
lookups. The localization is therefore **purely a resource**: one new folder plus a
`CFBundleLocalizations` entry in Info.plist. **No Swift file is modified**, so it adds no
merge surface to your ongoing work, and deleting the folder reverts the app to English.

**What I verified**

- 522 strings; `plutil -lint` clean
- bundle resolves `Layers → 图层`, `Blend mode → 混合模式`, `Check for Updates… → 检查更新…`
- builds and runs against 1.9.3 on macOS 15.6
- terminology follows the Photoshop Simplified Chinese glossary, so migrating users see
  familiar wording

**What I deliberately did not do**

1. **41 interpolated strings** (`Text("Current: \(w) × \(h) pixels")`) — these need the exact
   generated placeholder form per key; safer to do as a follow-up once the base is accepted.
2. **26 long help descriptions** — kept out to make this first diff easy to review.
3. **Enum display names** (blend modes, adjustment kinds, layer kinds). These are rendered as
   `Text(mode.rawValue)`, which bypasses `LocalizedStringKey`, so `.strings` cannot reach them.
   Localizing them **requires a code change** — that's your call, not mine to make unasked.

**The question**

1. Would you accept a resource-only localization PR as described?
2. Is there appetite for the **full** localization, including the code change needed for enum
   names? If yes I'll do it; if you'd rather keep the enums in English for consistency with
   Photoshop's own UI, that's a perfectly reasonable choice too.

**On demand** — this isn't coming out of nowhere:

- #315 has 12 reactions, #340 has 3. Both have been open for weeks with no reply.
- Greater China is one of Apple's largest markets, with a large professional base in
  photography, design and content production — exactly the compositing/post-processing
  audience Compositor targets.
- Because the change is resource-only, the benefit applies to every Chinese-speaking user at
  essentially zero maintenance cost on your side.

A full status report (scope, coverage table, verification log, remaining gaps) is in
`LOCALIZATION_REPORT.md` on the branch. Happy to rework any of it — terminology, file
structure, or splitting the diff into smaller PRs — to match how you'd like to review it.

Thanks for considering it.

---

*Branch: `intel-port` at `reading888-debug/Compositor`, based on `4ffa040` (1.9.3).*
*Note: that branch also contains an x86_64 port; the localization commit is independent and
can be reviewed on its own.*
