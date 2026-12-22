---
name: Gallformers
description: The Gallformers design system's rules, foundations and words on screen; values live in assets/css/system/tokens.css and the component catalog in docs/design-system/components.md.
---

# Design System: Gallformers

<!-- impeccable:design-map -->
Name: Gallformers
Rules:
- The One Primary Rule. One primary action (maroon fill) per screen region.
- The Link Color Rule. Links are ink blue everywhere, including in Markdown.
- The Word With The Color Rule. Color never carries meaning alone: a state chip has a word in it.
- The Contrast Rule. Every text pairing meets WCAG AA (4.5:1) in both themes.
- The Sentence Case Rule. Everything is in sentence case.
- The Two Labels Rule. Two label styles cover what small caps used to.
- The No Eyebrow Rule. No small label above a heading: the heading carries its own weight.
- The Cascade Layer Rule. Every stylesheet rule lives in a cascade layer (`base` or `components`), so a utility class on an element always wins over it.
Don't:
- Don't hand-roll a card, table, header, button or dialog.
- Don't use Tailwind palette colors, the default type scale, hex values, `dark:` variants or arbitrary values.
- Don't wrap a section in a panel, or put a region in a card.
- Don't use color for decoration, or color without a word.
- Don't use all-caps, tracked-out labels or eyebrows.
- Don't raise the conformance baseline.
Do:
- Do take a component from the catalog, and extend it when it almost fits.
- Do style with semantic tokens and let the density context size things.
- Do use a `section` (a heading on a rule) for a page region and a `panel` only for one separate object.
- Do give every state color a word, and keep chips to their fixed meanings.
- Do set what a Source wrote in Source Serif, and Gallformers' own words in Source Sans.
- Do keep one primary action per region and one `h1` per page, in the `page_header`.
Components (3): Icons, Motion, Where things live
Map: docs/design-system/components.md
Map: docs/design-system/patterns.md
Map: dev/gallformers_web/dev/design_system_live.ex
Map: assets/css/system/tokens.css
Map: assets/js/theme.js
Map: lib/gallformers_web/components/
Map: assets/css/system/fonts.css
Map: priv/static/fonts/
Full: .impeccable/design-full.md (read a section when you need its detail)

The full file's sections: Overview (the five rules); Colors (brand, neutral, state, dark mode); Typography; Layout (spacing and density, widths); Elevation and depth; Components (icons, motion, where things live); Content (voice, domain terms, labels, numbers and dates, messages); Accessibility; Changing the system (adding to it, replacing a component, mockups, the conformance ratchet).
