# UI Consistency Checklist

Use this checklist before merging UI-heavy changes.

## Surfaces

- Light mode is creamy white (`AppColors.matteLight` / `background`). Dark mode is charcoal (`AppColors.matteDark` / `darkCard`). Cards stay a step lighter than the page.
- New installs default to **dark**. OLED black, when enabled, only forces the scaffold to pure black. Cards stay charcoal.
- Module identity lives in `ModuleAtmosphere.signature()` and `ModuleCardFace.mark`. Page wash is the same cream or charcoal gradient for every module.
- Status colors stay semantic (`StatusInk` / `AppSemanticPill`). Do not use `Colors.grey`, `Colors.orange`, or other raw Material colors for text or borders.

## Chrome

- Module hubs: `OpsModuleScaffold(atmosphere: ModuleKind.…)`.
- Create and edit forms: `OpsFormScaffold(atmosphere: …)` with a sticky primary action. Inherit the parent module (conveyance form uses expenses, leave uses leave).
- List rows: compact `OpsListCard` or a short `CRMCard` (title, one fact line, status pill). Review actions sit at the end of the card, not as a full-width button row.
- FABs: `OpsCircularFab`. On shell tabs the scaffold lifts the button above the floating nav.
- Dialogs and sheets: `showOpsConfirmDialog` / `showOpsBottomSheet`.
- Bottom nav: floating pill (`FloatingPillNav` in the shell).
- Scroll frost (`ScrollEdgeBlur`) is only on Dashboard and More, and only after the page has scrolled.

## Forms

- One `OpsComposer` card: borderless title, then `OpsCapsuleWrap`.
- Short choices use `OpsMenuCapsule` (Remind, Repeat, trip type, leave length, category, status).
- Long lists (company, person, currency, KAM) use `OpsCapsule` and open a sheet with `SearchableDropdown`.
- Short typed values use `OpsInlineCapsule`. Dates and times use `OpsCapsule` and open the picker.
- Notes use `OpsComposerNote`.
- Keep existing validators and submit behavior. Do not send task Repeat to the invoice recurring API.

## Lists and states

- `ListPageState` / `AsyncScreenView` for async lists.
- On-page filters (person, period) are capsules, not full-width dropdown boxes.
- Filter sheets may still use searchable dropdowns.

## Motion

- Prefer `AppPageRoute` / `context.pushApp`.
- Create forms: `fullscreenDialog: true`.
- Do not change the splash cinematic or the shell tab transition.

## QA

- Light and dark: Dashboard, Attendance (history and team filters), Leave apply and edit, New deal, New order, Conveyance, Login.
- `flutter analyze` on the files you touched before finishing.
