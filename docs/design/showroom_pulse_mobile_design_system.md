---
name: "Showroom Pulse Mobile"
description: "White-first Android-first design system for Showroom Pulse motorcycle dealership operations in Pakistan, built from pure white, Windows card navy, and cyan accents."
---

## Overview

Showroom Pulse is an Android-first operations app for motorcycle showroom owners and staff in Pakistan. The interface is **Corporate / Modern** and **Minimalist**: crisp, high-legibility, typographic, and calm under pressure. Pure white canvases, fields, navigation bars, and button surfaces establish clarity, while a 6% tint of Windows card navy groups financial summaries and record cards. Cyan is reserved strictly for short selection indicators, progress tracks, and focused chart highlights—never for decorative fills or gradients.

## Colors

The system uses a single white-first mobile theme derived from three base primitives: White (`#FFFFFF`), Windows card navy (`#0F172A`), and Windows cyan (`#06B6D4`).

- **Canvas & Controls (`surface-canvas`, `surface-control`, `action-fill`):** Pure `#FFFFFF` for every page background, system bar, bottom navigation, input field, sheet, dialog, and secondary/icon button fill.
- **Primary Actions (`primary`, `on-primary`):** Solid Windows card navy (`#0F172A`) fill with pure white (`#FFFFFF`) label for primary buttons.
- **KPI & Card Surfaces (`surface-card`, `surface-kpi-cyan`, `surface-selected`):** Dim navy tint (`#E8EDF5`) for primary KPI and record summary cards; dim cyan tint (`#E0F7FA`) for cash and highlighted KPI cards; `#ECECEE` for pressed or selected surface states.
- **Ink & Outlines (`text-primary`, `text-secondary`, `border-subtle`, `border-control`):** `#0F172A` for primary text, amounts, and icons; 76% navy (`#474D5C`) for supporting labels and timestamps; 12% navy (`#E2E3E5`) for hairline dividers; 60% navy (`#6F747F`) for input and secondary control outlines.
- **Selected Accent (`accent-selected`):** `#06B6D4` paired with `#0F172A` text for active tab indicators, progress bars, and chart highlights.

```yaml
colors:
  white: "#FFFFFF"
  navy: "#0F172A"
  cyan: "#06B6D4"
  primary: "#0F172A"
  on-primary: "#FFFFFF"
  surface-canvas: "#FFFFFF"
  surface-control: "#FFFFFF"
  surface-card: "#E8EDF5"
  surface-kpi-cyan: "#E0F7FA"
  surface-selected: "#ECECEE"
  text-primary: "#0F172A"
  text-secondary: "#474D5C"
  icon-default: "#0F172A"
  border-subtle: "#E2E3E5"
  border-control: "#6F747F"
  border-focus: "#0F172A"
  action-fill: "#FFFFFF"
  action-ink: "#0F172A"
  accent-selected: "#06B6D4"
  overlay-scrim: "#0F172A"
```

## Typography

**Roboto** is used throughout for all display figures, headings, labels, body copy, and tabular currency columns. Use `tabular-nums` on all PKR amounts, dates, and counts so columns align cleanly.

```yaml
typography:
  display-lg:
    fontFamily: "Roboto"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: -0.25px
  headline-lg:
    fontFamily: "Roboto"
    fontSize: 24px
    fontWeight: 700
    lineHeight: 30px
    letterSpacing: -0.15px
  headline-md:
    fontFamily: "Roboto"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: 0px
  label-lg:
    fontFamily: "Roboto"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  body-md:
    fontFamily: "Roboto"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-strong:
    fontFamily: "Roboto"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  label-sm:
    fontFamily: "Roboto"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.1px
```

## Layout & Spacing

Base phone screens use a **390px** single-column fluid layout with **16px** page gutters and **16px** internal card padding. Sections are separated by **24px**, with **4px** and **8px** steps for fine alignment. Minimum interactive target size is **48px × 48px**; default inputs are **56px** tall, app bars are **56px**, and bottom navigation bars are **64px** above the safe inset. Tablet layouts (800px) use a two-column list/detail split for Home, Stock, and Installments.

```yaml
spacing:
  space-4: 4px
  space-8: 8px
  space-12: 12px
  space-16: 16px
  space-24: 24px
  space-32: 32px
  space-48: 48px
```

## Elevation & Depth

Flat surfaces with **Low-contrast outlines** and tonal card fills. Avoid heavy drop shadows, gradients, colored page backgrounds, and nested card grids. Routine list rows sit directly on `#FFFFFF` separated by `1px` `border-subtle` dividers. Record summaries and KPI groups use `surface-card` (`#F1F1F2`) with no border. Overlays, bottom sheets, and dialogs sit on `#FFFFFF` above a 32% navy scrim (`bg-overlay-scrim/32`).

## Shapes

Crisp, practical corner radii tuned to Android Material proportions: `8px` for buttons and form fields, `12px` for cards, `16px` for bottom sheets and dialogs, and `9999px` for status pills and navigation indicators.

```yaml
rounded:
  DEFAULT: 8px
  md: 12px
  lg: 16px
  full: 9999px
```

## Motion & Micro-interaction

Motion is purposeful feedback: fast, restrained, and immediately accessible. Never use decorative loops, count-up money animations, or pulsing dots. Under `prefers-reduced-motion`, transitions become instant or a <=100ms fade with no sliding or scaling.

```yaml
motion:
  reveal:
    duration: 160ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  push:
    duration: 220ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  step:
    duration: 200ms
    delay: 0ms
    timingFunction: cubic-bezier(0.4, 0, 0.2, 1)
  sheet:
    duration: 240ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  update:
    duration: 140ms
    delay: 0ms
    timingFunction: ease-out
  confirm:
    duration: 180ms
    delay: 0ms
    timingFunction: ease-out
  press:
    duration: 100ms
    delay: 0ms
    timingFunction: ease-out
```

## Voice & Content Strategy

- **Tone:** Plain-spoken, operational, and concise English tailored for Pakistani motorcycle showrooms.
- **Currency & Dates:** Always use PKR lakh grouping (`Rs 1,00,000`, `Rs 12,40,000`) with `tabular-nums` and `10 Dec 2026` date format.
- **Terminology:** Use **installment**, **contract**, **EMI**, **collection**, and **Borrowed Capital**. Preserve exact state labels: `Synced`, `Offline`, `Draft`, `Waiting for branch PC`, `Cash received · Pending sync`, `Posted`, `Needs attention`, `Read-only`, and `Demo · Nothing is saved`.
- **Actions:** One primary action per decision with a solid navy fill (`bg-primary`) and white label (`text-on-primary`). Use explicit verbs (`Post Sale`, `Record Collection`, `Sign In`, `Exit Demo`). Never use gradients, multicolored status badges, or `backdrop-blur`.

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Badge** → `@components/badge.html` — `badge-numeric`, `badge-dot`
- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Input Field** → `@components/input-field.html` — `input-field-text`, `input-field-icon`
- **Modal** → `@components/modal.html` — `modal-standard`, `modal-alert`, `modal-drawer`
