# Req Vex

The desktop Workspace uses cool gray surfaces with cobalt for the primary action and active controls. The request editor is white. The response surface is lightly tinted so the two panes remain easy to distinguish when both contain dense data.

## Color

| Role | Value | Use |
| --- | --- | --- |
| Shell | `#252D37` | Navigation tooltips and overlays |
| Rail | `#EDF0F3` | Sidebar, tab strip, and table headings |
| Canvas | `#F7F8FA` | Icon rail, composer, and response surface |
| Paper | `#FFFFFF` | Request editor, inputs, and dialogs |
| Ink | `#202833` | Primary text |
| Subtle | `#52606D` | Secondary text, HTTP methods, and glyphs |
| Border | `#D4DAE2` | Surface and control boundaries |
| Accent | `#2C519B` | Send, focus, and in-progress status |
| Accent hover / press | `#244687` / `#1D3971` | Primary button feedback |
| Selection | `#E5ECF9` | Active controls and selected requests |
| Success | `#24674F` | HTTP 2xx responses |
| Warning | `#81520E` | Redirects, unsaved changes, and truncation |
| Error | `#9C3D32` | Connection failures and HTTP errors |

HTTP methods use neutral monospace labels. The response status strip uses text alongside semantic color and keeps the code, elapsed time, and preview size visible while the body or headers scroll.

## Type and controls

Use Helvetica Neue on macOS and Segoe UI on Windows for interface text. Use Menlo or Consolas for URLs, methods, code, and measurements. Labels are 11–13 px, panel headings are 16 px, and dialog headings are 18 px.

`VexTheme` owns colors, text styles, and control dimensions. `VexButton` and `VexInput` use an 8 px radius. Interface icons use Lucide's 300-weight set at 16 px. Buttons show hover, selection, and keyboard focus. Inputs use a cobalt focus border and a pale blue selection fill. Button backgrounds, labels, icons, and focus borders use the same 140 ms ease-out and respect reduced-motion settings.

## Workspace layout

A 48 px icon rail switches between Workspace and History. The adjacent sidebar shows the selected section, with method labels aligned in a fixed-width column. The active request tab groups its method, title, and close button on one surface. The tab strip and composer sit above the work area. Request and Response have a 12 px draggable divider with arrow-key support. Each pane keeps its own content controls and scroll area. Before a request is sent, the Response pane shows a short prompt where the result will appear. The status strip appears when a request is sent.

The panes switch to Request and Response tabs when the work area is narrower than 680 px. Below 760 px overall, selecting Workspace or History opens its sidebar over the work area.

The footer shows the local workspace label and toggles for the Request and Response panes. A single visible pane fills the work area. Storage errors appear immediately above the footer.

Params and Headers extend to the pane edges with a fixed header and thin dividers between cells. Data rows are approximately 40 px tall, with longer response values able to wrap. Editable cells keep a cobalt border while focused.

## Traffic

Traffic uses the Workspace surfaces. The capture bar matches the 44 px tab strip on the rail color, with **Start capture** as the primary action and a status dot: cobalt while starting or stopping, success while capturing, error after a failure. Filters sit below it as section tabs. The request table has a pinned rail-colored heading row, 32 px rows on paper, and thin dividers between cells; it scrolls in both directions and keeps a minimum width of 820 px. Methods use method labels, status codes use the HTTP status colors, and URLs, addresses and measurements use the monospace face. The selected request uses the Selection color and opens a details pane on the trailing side.
