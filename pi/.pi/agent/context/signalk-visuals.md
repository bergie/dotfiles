# Signal K plugin UI and architecture specification

This document gives the architecture, aesthetic, and data-handling rules for UI components in Signal K plugins for the sailing vessel Lille Ø. Follow every rule when you build these interfaces.

## 1. Architecture and tech stack

- **Zero dependencies:** Use vanilla Web Components (`HTMLElement`), native ES Modules, and standard DOM APIs. Do not use build tools (Webpack, Vite, and similar), React, Vue, or external CSS frameworks.
- **Licensing:** If an external library or snippet is strictly necessary, it MUST be compatible with the EUPL-1.2 license.
- **Granular DOM updates:** Never re-render a component's entire HTML when data changes. Cache DOM references in `connectedCallback` (for example `this._valueEl = this.querySelector('.value')`). Update only `textContent` or specific attributes. This prevents layout thrashing.
- **Routing:** For single-page applications, use native `hashchange` event listeners for view navigation (for example `#/`, `#/settings`, `#/log`).

## 2. Branding

- **Favicon:** Use the plugin's app icon as the favicon. The app icon is the file that `signalk.appIcon` in `package.json` references. Reference it relative to the plugin's webapp URL, for example `<link rel="icon" href="../path/to/icon.png" />`. Keep a single source of truth for the icon. Do not duplicate the asset under a different name for the webapp. Keep other size variants of the icon when you need them for other reasons.
- **Theme color:** Register the base canvas background in a `<meta name="theme-color" content="#080a0c" />` tag. The value matches the constant `--bg-base`. The background stays dark in day and night modes, so a single static value is enough. Do not add per-mode media queries.

## 3. Signal K connection and data rules

- **Connection resilience:** Implement WebSocket connections with exponential backoff for reconnections. The UI must handle dropouts and show an offline state when the connection is lost.
- **Subscription throttling:** All delta subscriptions MUST set a `minRate` (for example `1000` or `5000` milliseconds). The only exception is high-frequency data (for example active steering or autopilot). This prevents client overload, battery drain, and excessive DOM updates.
- **Units and meta:** Do not hardcode units. Fetch the path's `meta` object from the Signal K full tree and format values to standard SI rules.
- **ISO prefixes:** Scale values automatically for readability with ISO prefixes. Display `1200 W` as `1.2 kW`. Display `15000 Wh` as `15 kWh`.
- **Time and dates:** Show every time either as local ship time with no zone specifier, or as UTC with an explicit `Z` suffix.
    - Correct: `14:30` (local), `04:30Z` (UTC).
    - Incorrect: `14:30 LST`, `14:30 GMT+2`.
    - Format dates as `YYYY-MM-DD`.
    - The `environment.time.timezoneOffset` path supplies the ship's time offset from UTC, encoded as `(-)hhmm` (for example `200` or `-930`). Use it if a plugin that publishes it is installed.

## 4. Environment and theme (day/night reactivity)

The UI listens to the Signal K `vessels.self.environment.mode` delta. The host applies `data-mode="night"` or `data-mode="day"` to the root `<html>` tag.

- **No white mode:** The background stays dark in both modes to keep the hardware console aesthetic.
- **Intensity shift:** Day mode raises the brightness and saturation of the semantic colors and text. This fights glare and keeps the screen dark. Night mode dims these colors to protect dark adaptation (rhodopsin).

```css
:root {
    /* Base Canvas (Constant) */
    --bg-base: #080a0c;
    --bg-panel: #111414;
    --bg-panel-muted: #0a0c0c;
}

/* Day Mode (High Visibility/Saturation) */
:root[data-mode="day"] {
    --color-green: #8dfcbb;
    --color-teal: #66c6db;
    --color-orange: #fca847;
    --color-red: #ff5e5e;
    --color-grey: #666666;

    --text-main: #ffffff;
    --text-muted: #a0a0b5;
}

/* Night Mode (Tactical/Dimmed) */
:root[data-mode="night"] {
    --color-green: #4a7555;
    --color-teal: #33616b;
    --color-orange: #8a5318;
    --color-red: #8f3333;
    --color-grey: #333333;

    --text-main: #c4c4c4;
    --text-muted: #666677;
}
```

## 5. Layout and use context

The interface must scale between two modes of operation:

- **Phone (on-watch mode):** Collapse layouts to a single column. Touch targets (buttons, inputs) must be at least `48x48px`. Vessel motion and wet hands demand large targets.
- **Desktop and laptop (nav station mode):** Use multi-column CSS grids, dense information layouts, and side-by-side map and data views.
- **Fluid layouts:** Use `clamp()`, CSS Grid (`auto-fit` or `auto-fill`), and Flexbox. Components must resize with fluid sizing and not rely only on rigid breakpoints.

## 6. Visual aesthetic ("tactical sci-fi")

- **Geometry:** Strictly flat. Set `border-radius: 0` everywhere. No drop shadows and no gradients.
- **Brackets:** Use CSS pseudo-elements (`::before`, `::after`) to create 2px corner brackets on the edges of components. The brackets look like hardware mounting brackets.
- **Borders:** Use faint, semi-transparent inner borders (`1px solid rgba(var(--theme-color-rgb), 0.3)`) to define panel edges.
- **Theme classes:** Components must support the CSS classes `.theme-green`, `.theme-teal`, `.theme-orange`, `.theme-red`, and `.theme-offline`. Each class assigns a local `--theme-color` variable and applies an ultra-faint background tint of that color.

## 7. Typography rules

- **Fonts:** Base UI: `system-ui, -apple-system, sans-serif`. Telemetry and data: `ui-monospace, 'Fira Code', monospace`.
- **Headers and labels:** Uppercase, small (for example `0.85rem`), bold, tracked out (`letter-spacing: 0.1em`). Color matches `--theme-color`.
- **Data values (the payload):** Large (for example `2.5rem`), bold, `--text-main`, with `font-variant-numeric: tabular-nums;`.

## 8. Forms and controls

Strip all default browser styling (`appearance: none;`). Forms must look and behave like hardware inputs.

- **Text and number inputs:** Use transparent backgrounds with a solid 2px `--color-grey` bottom border. On `:focus`, transition the bottom border to the active `--theme-color`. Input text must be monospace.
- **Number inputs (GOV.UK guidance):** Prefer `type="text"` with an `inputmode` attribute (`numeric` for integers, `decimal` for unsigned decimals) over `type="number"`. The attribute selects the right mobile keypad and avoids `type="number"` quirks: scroll-wheel value changes, parsing that depends on locale, and ambiguous `e`/`+` entry. Always validate and parse in JavaScript. Never trust the input type. **Caveat for signed values:** the compact `numeric`/`decimal` keypads on iOS have no minus key. For fields that accept negative values (for example latitude and longitude with S or W hemispheres), use one of these options. Option 1: `type="number"` without an `inputmode` override. iOS then shows its numbers-and-punctuation keyboard. Android shows its numeric pad. Both include `-`. Option 2: a hemisphere toggle (`N/S`, `E/W`) beside an unsigned field.
- **Buttons:** Transparent background, 1px solid `--theme-color` border, uppercase monospace text. On `:hover` or `:active`, invert the colors (the background becomes `--theme-color`, the text becomes `--bg-base`).
- **Toggles and switches:** Use sharp, rectangular sliding switches or bracketed toggle buttons `[ ON ] / [ OFF ]`.

## 9. Map viewers and canvas containers

For plugins that render charts, weather routing, or WebGL canvases:

- **Containment:** Wrap the map in a standard `.sk-card` to inherit the corner brackets and framing.
- **Overlays:** Map controls (zoom, layer toggles) must float above the map with absolute positioning. Use semi-transparent dark backgrounds (`background-color: rgba(17, 20, 20, 0.8)`) with sharp 1px borders.
- **Sizing:** On desktop, map containers must use the available viewport height (for example `calc(100vh - 100px)`). On mobile, set a strict minimum height (for example `min-height: 50vh`) so scrolling stays possible.

## 10. Terminal logs and pseudo-consoles

For event history, connection status, or diagnostics, use auto-scrolling pseudo-consoles.

- **Layout:** Use a 3-column CSS grid (`Timestamp | Message | Status`).
- **Typography:** Use the monospace data font for the whole console (`ui-monospace, 'Fira Code', monospace`).
- **Styling:** Timestamps are `--text-muted`. Messages are `--text-main`. Status brackets (for example `[ OK ]`, `[ FAIL ]`, `[ WARN ]`) must sit at the right edge and take their color from the semantic theme variables.
- **DOM performance:** The console must work as a circular buffer. JavaScript MUST enforce a maximum line count (for example 50 lines). Remove the oldest `ChildNode` when you append a new one. This prevents memory leaks and DOM bloat.
