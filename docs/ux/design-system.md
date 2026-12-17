# Design System and Navigation

This document describes the visual language, the navigation model, and the accessibility rules of the Flutter client. The code lives in `frontend/lib/core/theme`, `frontend/lib/core/layout`, and `frontend/lib/core/widgets`.

## Principles

- **Intuitive first**: the home screen tells the user what to do next; the navigation follows the order of the real workflow.
- **Playful but readable**: every section has its own accent colour, always paired with an icon and a text label.
- **Accessible by default**: web, iOS, and Android share the same rules, and tests guard the contrast of every colour pair.

## Colour

The palette is generated from one seed colour (`AppTheme.seed`) with Material 3's vibrant scheme, plus a small extension (`AppColors`) with six section accents and three status colours.

| Accent | Used for |
|---|---|
| Violet | Home and competitions |
| Pink | Seasons |
| Teal | Teams |
| Orange | Venues and data import |
| Blue | Schedules |
| Green | Audit |

Rules:
- Text and icons on a coloured surface use the paired `onContainer` colour. Every pair keeps at least 4.5:1 contrast (WCAG 2.2 SC 1.4.3) in the light, dark, and high contrast themes, and `app_theme_contrast_test.dart` fails the build otherwise.
- Colour never carries meaning alone: status always includes an icon or a text.
- Light, dark, and high contrast themes follow the operating system or browser setting.

## Navigation

All top-level destinations are declared once in `app_destinations.dart`.

| Window width | Navigation |
|---|---|
| Under 600 | Bottom bar with Inicio, Temporadas, Equipos, Calendarios, and **Más** (Competiciones, Instalaciones, Auditoría, Importar datos, and log out) |
| 600 to 999 | Side panel with icons and labels |
| 1000 and above | Side panel grouped by stage: Configurar, Planificar, and Datos |

The bottom bar stays within five items, as Material recommends for compact windows. To change which destinations appear in it, set `onCompactBar` in `app_destinations.dart`.

Related screens link to each other: a competition opens its seasons, the home screen links the next step of the setup, and the empty states offer the action that resolves them.

## Accessibility rules

- Interactive targets measure at least 48 dp; the theme pads them on web and desktop too (`MaterialTapTargetSize.padded`). WCAG 2.2 SC 2.5.8 requires 24 px as the minimum.
- Custom controls expose `Semantics` with a label, role, selected state, and tap action.
- Screen headings use `Semantics(header: true)`; changing messages such as errors use `liveRegion`.
- Text follows the system text scale and is never clamped; layouts wrap instead of truncating where possible.
- Every icon button has a tooltip.
- Keyboard users can reach every control in a logical order; focus is visible on inputs and buttons.
- Mouse and trackpad can drag scrollable areas on web and desktop (`AppScrollBehavior`).
- Decorative graphics are excluded from the semantics tree.

## Shared components

| Component | Purpose |
|---|---|
| `AppShell` | Adaptive navigation |
| `AppListBody` | Body of a list screen: loading skeleton, error, empty, "no results", and the list itself |
| `AppListCard` | List item with a coloured icon, title, details, status chips, selection checkbox, and actions |
| `AppStatusChip` | Read-only status badge; always an icon plus a label, with a success, warning, info, or neutral tone |
| `AppSearchField` | Search box with clear and search buttons; searches on Enter |
| `AppPager` | Previous and next controls with a live "page x of y" label |
| `AppEmptyState` | Empty and error states with one or two clear actions |
| `AppColors` | Accents and status colours |

List screens (teams, venues, competitions, and seasons) follow one layout: search on top, cards in the middle limited to 900 px, and the pager at the bottom. Pull to refresh is available on touch devices.

## Calendars and audit

- The **Calendarios** destination lists the seasons and offers, for each one, the calendar, the weekly availability, the round preparation, and the audit.
- `PlanningGameCard` shows each match with a status chip (confirmed, pending, no schedule, provisional, or assigned), the date and the field, notes, and only the actions that apply to its state.
- Audit status colours switch between a dark variant on light themes and a light variant on dark themes, and keep 4.5:1 contrast on cards. `audit_labels_contrast_test.dart` guards it.

## Checklist for a new screen

1. Use theme colours; for accents, use `AppColors.of(context)`.
2. Give every interactive element a label, a tooltip, or visible text.
3. Check the screen at a phone width, a tablet width, and a desktop width, and with the text scale at 200%.
4. Navigate it with the keyboard only and with a screen reader (TalkBack, VoiceOver, or the browser).
5. Add an empty state with an action instead of a blank list.
