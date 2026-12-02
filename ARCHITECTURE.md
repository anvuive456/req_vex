# Architecture

Req Vex is split into four layers under `lib/`. Each layer imports only the
layers listed for it; `test/architecture_test.dart` enforces this.

| Layer | Contains | May import |
| --- | --- | --- |
| `domain/` | Immutable models and pure rules (`RequestData`, `CapturedRequest`, `TrafficFilter`) | `domain` |
| `application/` | Use cases and ports — `abstract interface class` contracts such as `RequestTransport`, `WorkspaceRepository`, `TrafficCapture` | `domain`, `application` |
| `data/` | Port implementations: files, HTTP, processes, platform channels, JSON codecs | `domain`, `application`, `data` |
| `presentation/` | Widgets, view models, theme | `domain`, `application`, `presentation` |

`domain/` and `application/` never import Flutter, `dart:io`, or `dart:ui`.
Only `lib/main.dart` and `lib/presentation/req_vex_app.dart` choose concrete
`data/` implementations, which reach the UI through constructor parameters.

## Features

A feature is a folder inside each layer, not a top-level folder. Traffic
capture, for example:

```
domain/traffic/        captured_request, network_connection, traffic_filter
application/traffic/   traffic_capture (CaptureSession, events), traffic_services
data/traffic/          mitm_traffic_capture, system_connection_monitor, …
presentation/traffic/  traffic_view_model, traffic_panel, traffic_table, …
```

## Presentation

- `shell/AppShell` owns the screen view models, the icon rail, and the switch
  between Workspace and Traffic.
- A screen has one `ChangeNotifier` view model with private state and public
  getters. Widgets receive the model and stay stateless where possible.
- Split state by reason to change: `WorkspaceLayout` (pane sizes),
  `SidebarFilter` (filter text and expansion), `WorkspaceViewModel` (tabs and
  persistence), `WorkspaceActions` (flows that open dialogs).
- Dialog flows take a `BuildContext` and check `context.mounted` after each
  `await`. Shared dialogs live in `dialogs/vex_dialogs.dart`.
- Colors and text styles come from `VexTheme`; do not write `Color(0x…)` in
  widgets.

## Conventions

- One public type per file, `snake_case.dart` named after it.
- Relative imports inside `lib/`, sorted (`directives_ordering`).
- `flutter analyze` must report no errors; see `analysis_options.yaml`.
- Fire-and-forget futures are wrapped in `unawaited(...)`.
