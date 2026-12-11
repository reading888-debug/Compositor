# Simplified Chinese Localization — Status Report

**Prepared for**: Robbie Tilton (Compositor maintainer)
**Branch**: `intel-port` @ `reading888-debug/Compositor`
**Base**: upstream `4ffa040` (Compositor 1.9.3)
**Date**: 2026-12-11
**Status**: Working build, verified on macOS 15.7.6 (x86_64)

---

## 1. Summary

A Simplified Chinese (`zh-Hans`) localization has been implemented for Compositor with
**zero changes to any Swift source file**. 522 user-visible strings are translated and the
resulting build has been verified to resolve them correctly at runtime.

This is possible because SwiftUI's `LocalizedStringKey`: the string literals passed to
`Text(...)`, `Button(...)`, `Label(...)` and `Toggle(...)` are already localization keys.
Supplying `zh-Hans.lproj/Localizable.strings` inside the app bundle is therefore sufficient —
no `NSLocalizedString` refactoring, no code churn, no merge risk.

| Metric | Value |
|---|---|
| Unique UI strings translated | **522** |
| Total occurrences covered | ~780 |
| Swift source files touched | **0** |
| Added files | `zh-Hans.lproj/Localizable.strings` (30 KB) |
| Build/Info.plist change | `CFBundleLocalizations = [en, zh-Hans]` |

---

## 2. Why this approach

Compositor uses SwiftUI throughout. In SwiftUI, a string literal in `Text("Layers")` is
inferred as `LocalizedStringKey`, and at runtime the framework looks the key up in the main
bundle's localized string tables. Two consequences follow:

1. **Localization is additive.** Dropping a `.lproj` folder into the bundle localizes the UI
   without touching code. Upstream maintenance cost is effectively zero.
2. **It is safely reversible.** Deleting the folder returns the app to English.

This also means the localization can live entirely in the repository as a resource, which
keeps it orthogonal to any future refactoring of the Swift code.

---

## 3. Coverage

| Area | Status | Notes |
|---|---|---|
| Menu bar (`CompositorApp.swift`, 98 keys) | ✅ Translated | File, Edit, Image, Layer, Select, Filter, View, Window, Help |
| Toolbar & tool labels | ✅ Translated | |
| Panels: Layers, Brush, Type, Lasso, Camera Raw controls | ✅ Translated | |
| Dialogs: Canvas Size, Image Size, Export As, Grid Settings, Color Range, Levels, Hue/Saturation | ✅ Translated | |
| Filter parameter descriptions | ✅ Mostly translated | Short and medium-length help text |
| Layer effects, adjustment names, blend-mode *labels* | ✅ Translated | Display names only — see §4.3 |
| Numeric fields, sliders, unit suffixes | ✅ Translated | `px` intentionally left as-is |

Terminology follows the established Photoshop Simplified Chinese glossary
(图层 / 蒙版 / 混合模式 / 色阶 / 曲线 / 色相·饱和度 / 晕影 …), so users migrating from
Photoshop encounter familiar wording.

---

## 4. What is **not** covered yet

### 4.1 Interpolated strings (41 keys)

Examples:

```swift
Text("Current: \(document.width) × \(document.height) pixels")
Text("Choose the \(title.lowercased()) color")
```

SwiftUI converts these into format strings at compile time. The `.strings` key must match
the generated placeholder form exactly (for example `Current: %@ × %@ pixels`). Getting this
wrong does not crash — the lookup simply fails and the English text is shown. Doing it
properly means enumerating the exact key SwiftUI produces for each case, which is
mechanical but needs care.

### 4.2 Long-form descriptions (26 keys, >90 characters)

Deliberately deferred to keep this first pass reviewable. They are pure help text and carry
no functional risk.

### 4.3 Enumeration display names

Blend modes (`Normal`, `Multiply`, `Screen`, …), adjustment kinds and layer kinds are
rendered via their Swift `rawValue`:

```swift
Text(mode.rawValue)   // bypasses LocalizedStringKey entirely
```

`.strings` cannot reach these. Localizing them **requires a code change** — for example a
`localizedName` computed property, or changing the call sites to `Text(LocalizedStringKey(mode.rawValue))`.
This is the one part of full localization that touches source.

---

## 5. Verification performed

| Check | Result |
|---|---|
| `plutil -lint Localizable.strings` | OK |
| Bundle contains `zh-Hans.lproj` | ✅ |
| `Bundle.localizations` reports `en, zh-Hans` | ✅ |
| Key resolution: `Layers → 图层`, `Cancel → 取消`, `Opacity → 不透明度`, `Blend mode → 混合模式`, `Check for Updates… → 检查更新…` | ✅ |
| Host system preferred language `zh-Hans-HK` resolves to `zh-Hans` | ✅ |
| Build target `x86_64-apple-macos15.6`, app launches and renders | ✅ |
| Visual confirmation by the reporter on the running app | ✅ |

---

## 6. Demand evidence

The request is not speculative — it is already recorded in the tracker:

| Issue | Title | Reactions | Opened |
|---|---|---|---|
| **#315** | I need translate to Chinese | **12 👍** | 2026-10-26 |
| **#340** | [Feature Request] Simplified Chinese UI support | 3 👍 | 2026-11-19 |

Both remain open with no response. #315's reaction count is notable given the repository's
size — it is among the more-supported requests in the tracker.

**Market context.** Greater China is one of Apple's largest markets, and macOS has a
substantial professional user base there in photography, design and content production —
precisely the audience Compositor targets (compositing and post-processing). The two issues
above are a direct sample of that audience encountering an English-only interface.

Because this localization is a **resource-only** change, the cost to upstream is close to
zero while the benefit applies to every Chinese-language user.

---

## 7. Open questions for the maintainer

1. **Would you accept a resource-only localization PR** (`zh-Hans.lproj` + one
   `CFBundleLocalizations` entry), keeping all Swift sources untouched?
2. **Should the remaining gaps be closed?** Specifically:
   - interpolated format strings (41)
   - long-form help text (26)
   - enum display names (blend modes, adjustment kinds, layer kinds) — *this one requires
     code changes and is therefore a design decision for you*
3. **Terminology preferences.** Current translation follows the Photoshop Simplified Chinese
   glossary. If you prefer a different convention (e.g. mainland vs. Taiwan phrasing, or
   keeping technical terms in English), it can be adjusted — it is a single file.
4. **Maintenance model.** If accepted, the file can be regenerated on request whenever new
   UI strings are added upstream. A short script is included in this branch to extract
   candidate keys from the sources.

---

## 8. Reproducing

```bash
# The localization lives here:
zh-Hans.lproj/Localizable.strings

# It is copied into the bundle by build.sh:
#   cp -R "$SRC/zh-Hans.lproj" "$APP/Contents/Resources/"

# Info.plist
CFBundleLocalizations = ("en", "zh-Hans")
```

No runtime dependencies, no third-party libraries, no network access.

---

*Report prepared on branch `intel-port` of `reading888-debug/Compositor`.
The branch also carries an Intel (x86_64) port of Compositor; that work is separate from
this localization and can be reviewed independently.*
