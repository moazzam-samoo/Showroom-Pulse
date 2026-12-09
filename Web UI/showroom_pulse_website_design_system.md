---
name: "Showroom Pulse Website"
description: "White-canvas, Windows-navy, and cyan design system for the Showroom Pulse public website and Windows app update companion."
---

# Showroom Pulse Website Design System

## Overview

Showroom Pulse is Windows software for motorcycle showrooms in Pakistan. The public website and connected Windows update companion share a crisp, minimal, utilitarian aesthetic built on pure white canvases, Windows navy ink and outlines, and cyan selection and progress accents. The tone is plain-spoken, trustworthy, and task-driven—free of gradients, saturated panels, decorative badges, floating shapes, or heavy shadows.

## Colors

Everything in the interface derives from three primitives: pure white (`#FFFFFF`), Windows navy (`#0F172A`), and cyan (`#06B6D4`). Cards use a 6% navy tint over white (`#F1F1F2`), and selected/pressed states use an 8% navy tint (`#ECECEE`). Primary buttons use a white fill with a 1.5 px navy outline and navy label. Errors, success, and warnings use navy icons with readable text rather than saturated colored banners.

```yaml
colors:
  white: "#FFFFFF"
  navy: "#0F172A"
  on-navy: "#FFFFFF"
  cyan: "#06B6D4"
  cyan-ink: "#0E7490"
  cyan-soft: "#E6F8FB"
  surface: "#FFFFFF"
  on-surface: "#0F172A"
  surface-card: "#F1F1F2"
  on-surface-card: "#0F172A"
  surface-selected: "#ECECEE"
  on-surface-selected: "#0F172A"
  text-secondary: "#494F5D"
  border-subtle: "#E2E3E5"
  border-control: "#6F747F"
  border-focus: "#0F172A"
```

## Typography

**Roboto** is used across all display, heading, body, and metadata roles. Versions, file sizes, and progress figures use `tabular-nums`, and filenames wrap cleanly on narrow viewports. Rounded-outline icons (Material Symbols Outlined, 20–24 px, 2 px stroke) pair with visible labels.

```yaml
typography:
  hero:
    fontFamily: "Roboto"
    fontSize: 48px
    fontWeight: 700
    lineHeight: 56px
    letterSpacing: -0.5px
  hero-mobile:
    fontFamily: "Roboto"
    fontSize: 32px
    fontWeight: 700
    lineHeight: 40px
    letterSpacing: -0.25px
  page-title:
    fontFamily: "Roboto"
    fontSize: 36px
    fontWeight: 700
    lineHeight: 44px
    letterSpacing: -0.25px
  page-title-mobile:
    fontFamily: "Roboto"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 36px
    letterSpacing: 0px
  section:
    fontFamily: "Roboto"
    fontSize: 24px
    fontWeight: 600
    lineHeight: 32px
    letterSpacing: 0px
  subsection:
    fontFamily: "Roboto"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 26px
    letterSpacing: 0px
  body:
    fontFamily: "Roboto"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0px
  body-strong:
    fontFamily: "Roboto"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: 0px
  meta:
    fontFamily: "Roboto"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  meta-strong:
    fontFamily: "Roboto"
    fontSize: 14px
    fontWeight: 500
    lineHeight: 20px
    letterSpacing: 0px
```

## Layout & Spacing

Desktop (`>= 1024px`) frames at 1440 px (validated at 1280 px) with a centered 1200 px max-width container and 24 px gutters. Tablet (`768px–1023px`) frames at 768 px with one or two columns. Phone (`< 768px`) frames at 390 px (validated at 360 px) with 16 px gutters and stacked cards. Long-form reading measures are capped at 680–760 px, and touch targets are at least 44 × 44 px.

```yaml
spacing:
  xs: 8px
  sm: 12px
  md: 16px
  lg: 24px
  xl: 32px
  2xl: 48px
  3xl: 64px
  4xl: 80px
```

## Elevation & Depth

Flat tonal and outline hierarchy without heavy drop shadows or glassmorphism. The page canvas is pure `#FFFFFF`, grouped content cards (installer summary, editions, release summaries) sit on `#F1F1F2` (6% navy over white), and product preview frames use a crisp 1 px subtle border (`#E2E3E5`). Keyboard focus uses a 2 px solid `#0F172A` ring with a 2 px offset.

## Shapes

Restrained, utilitarian corner radii: 8 px for buttons and form fields, 12 px for cards and product preview frames, and 16 px for dialogs and overlays.

```yaml
rounded:
  DEFAULT: 8px
  md: 12px
  lg: 16px
  full: 9999px
```

## Motion & Micro-interaction

Motion is brief, purposeful, and honors `prefers-reduced-motion` (instant to 100 ms fades without position shifts). Page navigation loads immediately without blocking transitions.

```yaml
motion:
  reveal:
    duration: 160ms
    delay: 0ms
    timingFunction: ease-out
  update:
    duration: 140ms
    delay: 0ms
    timingFunction: ease-out
  sheet:
    duration: 220ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  press:
    duration: 100ms
    delay: 0ms
    timingFunction: ease-out
  confirm:
    duration: 180ms
    delay: 0ms
    timingFunction: ease-out
  reduced:
    duration: 100ms
    delay: 0ms
    timingFunction: linear
```

## Voice & Content Strategy

- **Tone:** Concise, plain-spoken, and practical. Use sentence case for headings, buttons, and navigation labels.
- **Terminology:** Consistently use **Stock**, **Sales**, **Installments**, **Reports**, **Available cash**, **Lifetime**, and **Cloud**. Describe mobile or multi-branch capabilities as planned until publicly released.
- **Action labels:** Name the outcome clearly (**Download for Windows**, **Download setup**, **Explore features**, **Copy download link**, **Try download again**).
- **Fixtures:** Use version **1.0.5**, installer `ShowroomPulse_Setup_v1.0.5.exe`, and architecture **Windows x64** consistently across the website and Windows update companion.

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Alert** → `@components/alert.html` — `alert-info`
- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
