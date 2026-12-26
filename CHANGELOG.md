## 0.3.0

- All 121 components of the catalog render. The last 40:
  - Practice: ChoicePicker, Radio, TextArea, Slider, FlashcardFlip,
    Accordion, Tabs, Tooltip, Popover (with PopoverTrigger and
    PopoverContent) and Modal.
  - Inputs: SegmentedControl, DateTimeInput, Pressable, Combobox, Switch,
    DatePicker, ButtonGroup and ChipSelect.
  - Charts: Heatmap, RadarChart, CandlestickChart, Treemap, SankeyChart and
    Gauge.
  - Media: Map, Favicon, Video, AudioPlayer, HtmlView, ImageGrid,
    ImageGallery, VideoEmbed and CarouselMediaItem.
  - Text and states: CodeBlock, Kbd, ShimmerText, Skeleton and EmptyState.
- Map uses OpenFreeMap's Positron and Dark styles
  (`A2uiMapTiles.standardStyleUri`, `standardDarkStyleUri`).
- YouTube, Vimeo and HtmlView show in a frame on the web only. Elsewhere a
  video's picture opens it in the browser and HtmlView draws a static page.
  Video and audio files play through `video_player`; on Windows and Linux
  they are links.
- Tooltip, Popover, Modal and the pickers draw in the nearest Overlay, above
  every clip, and stay on screen.
- A Modal without `maxWidth` is at most 480px wide. CopilotKit's is at most
  1920px, as its default of 480 counts in 4px steps.
- A child named inside a list of objects (`Tabs.tabs[].child`,
  `Accordion.items[].child`) is mounted from a bound list too.
- Fixed on the web: Enter on a focused Button did nothing (Space worked).
- Fixed: inside a `scrollable` container, Enter and Space did not press the
  focused control.
- Fixed: in a Row, charts, cards and full-width inputs keep the sizes they
  have in the browser instead of being squeezed or overflowing.
- Fixed: `width`, `minWidth` and `maxWidth` count on the surface's root and in
  a List, a Grid and a Flow too, where a component used to fill its place: a
  Card with `maxWidth: 110` as the root is 440px wide.
- Fixed: a Text beside a full-width input in a Row no longer breaks inside its
  word.
- Fixed: a mouse press on a control after typing in a text field gives that
  control the focus, so Enter and Space work on it at once.
- Fixed: vertical EntityCards side by side end at the same height, and a
  percentage `width` is taken once, not twice, in a Column or a Row.
- Fixed: a Carousel keeps the slide the user scrolled to when the agent sends
  another literal `activeIndex`.
- Fixed: a Form that finds an invalid field, and arrow keys that move the
  focus, scroll to the control they focus.
- Links, card links and the arrows of a Carousel and a Table tell a screen
  reader when they take the keyboard's focus.
- New dependencies: `video_player` (which a2ui_flutter already brings),
  `web` and `flutter_widget_from_html_core`.
- `A2uiChartColors` has a new colour, `treemapLabel` (the names on a
  Treemap's cells).
- A playground chart whose `height` is not a finite number (`1e400` in JSON)
  is drawn 1px tall, as in the browser; it used to break the page's layout.
- A text field's placeholder is no longer added to its label for screen
  readers: it names a field without a label, and is its hint otherwise.
- Citation draws: an inline source marker that opens a 280px source card
  (favicon and source, title, snippet, an "Open source" link) on hover or
  click, kept on screen near its edges.
- The network pictures of cards and Markdown are decoded near the size they
  are drawn at, no longer at the file's full size, so they take less memory.
  A URL that failed is skipped for 5 minutes.
- Fixed: map pins sit on their place, Avatar's initials are centred at any
  text size, and FollowUp's text follows the surface's text size.
- Avatar, AvatarGroup, DataTable and RadialProgress draw. Their colours,
  card surface and radius follow the theme, including a Material colour
  scheme.

## 0.2.2

- The playground's maps (pins, the route, the header badge and chips),
  EventCard, ProfileCard, ReceiptCard and RecipeCard, Quote and
  LocationCard's Directions take a host's accent: the playground's accent
  tone (`A2uiTone.accent`), which `A2uiKitTheme.fromColorScheme` sets to the
  scheme's primary, with its on-primary on filled pins and buttons. With the
  playground's own accent, every one keeps CopilotKit's colour, as before.
- A shorter package description (pub.dev shows 60 to 180 characters).

## 0.2.1

- LinkCard draws: favicon and domain, title, description and thumbnail. A
  click opens the page, or sends `onClick` when that is bound. 76 of the
  catalog's 121 components render; the other 45 validate and draw nothing
  yet.
- WeatherCard, ProfileCard, ReceiptCard, EventCard, StockTicker and
  RecipeCard draw.
- MapView, RouteMap, LocationCard and PlaceList draw on `flutter_map` with
  the playground's MapLibre styles (CARTO Voyager / Dark Matter, OpenFreeMap
  Liberty).
- A map or domain card clips its content inside its border, so a map no
  longer paints over the border's corners; Timeline's current step has a
  round halo; clickable chips and EntityCards show the click cursor.
- The example app's gallery looks like the playground's (a2ui.open.bot).
- Markdown: `$$…$$` inside a sentence is inline maths, as Streamdown reads
  it: the words before and after it stay on its line, and a line holding a
  tall formula grows to hold it. It used to start a line of its own.
- Math: a display formula wider than its box scrolls sideways in any box
  that holds it, a Row and a centred Column included, where it was clipped
  at the box's edge, and shows a scrollbar under it while it is wider.
- Checked against CopilotKit and kept as it draws them: a Table's `caption`
  is for screen readers only; BarChart cuts a category label at 12
  characters (18 when horizontal) and writes its `unit` after the value
  with a space ("500 ₹").

## 0.2.0

- TagList, Quote, PulseIndicator, Carousel and CarouselItem draw. 65 of the
  catalog's 121 components render; the other 56 validate and draw nothing
  yet.
- Agenda, Timeline, ComparisonTable, Progress, Rating, EntityCard and
  FollowUp draw.
- `package:a2ui_kit/macros.dart` expands the FlightCard and WeatherReport
  macros into standard components (`a2uiKitMacros`), as the playground's
  server does. WeatherReport's `fetchWeather` calls Nominatim and
  Open-Meteo. The main import does not export it.
- Blueprint, the playground agent's stand-in while a component's props are
  still streaming, draws when `A2uiKitOptions.includeBlueprint` is set. It
  stays out of the exported catalog.

## 0.1.0

The first release: 53 of the catalog's 121 components draw, and the other 68
validate and draw nothing yet.

- The playground catalog (`a2uiKitCatalog`) and the standard catalog
  (`a2uiKitStandardCatalog`): all 121 components and 16 functions with
  CopilotKit's exported JSON Schemas, generated from `catalog.json`. Typed
  props views and enums for every component.
- The catalog documents for agents (`a2uiKitCatalogDocument`,
  `a2uiKitInferenceCatalogDocument`) and `a2uiKitCatalogPrompt`.
- Layout: Box, Column, Row, Grid, GridItem, Card, Flow, FlowItem, Section,
  Spacer and Divider, on a CSS flexbox and a CSS grid layout, so containers
  shrink, wrap, gap and stretch as they do in the browser.
- Text: Title, Heading, Text, Caption, Label, Bold, Italic, Underline,
  Strikethrough, Badge, Blockquote, Code, Markdown, Math (TeX typeset as
  KaTeX typesets it, inline and as display blocks, with environments,
  equation tags and KaTeX's error display) and Link. A Text's inline
  children continue its line.
- Data: Table, TableSection, TableRow and TableCell, laid out as Chromium
  lays out an HTML table (column sizing, spans, fixed layout, collapsed
  dividers, a sticky header) and read by screen readers as a table; List,
  ListItem, KeyValueList, Stat and StatGroup.
- Charts: the playground's LineChart, AreaChart, BarChart, PieChart,
  ScatterChart and Sparkline, and CopilotKit's standard Chart (bar, line,
  area, scatter, pie, donut), with tooltips and crosshairs for the pointer,
  a tap and the arrow keys, and a table of the data for screen readers.
- Forms: Form, TextField, Select, CheckBox, RadioGroup and Button, with
  write-back of input values, `checks`, Form validation and submission, and
  event arguments (`writableProps`, `eventArguments`).
- Media and notices: Image, Icon (Lucide, drawn from lucide-react's own icon
  nodes), Svg (paths, circles, rects, lines and text with a viewBox), Alert
  and Callout.
- All 16 functions, `calc` and `series` included; the formatters,
  `pluralize`, `and`, `or`, `not` and `formatString` are ports of
  CopilotKit's, with its test vectors.
- `A2uiOperationValidator` (operations CopilotKit refuses),
  `A2uiIdNormalizer` (component ids that are not identifiers) and
  `A2uiUserOwnedData` (what the user typed stays when the agent writes the
  same data again).
- The "Couldn’t display this part" fallback for invalid props, a component
  that throws, a cyclic reference and an unknown type.
- `A2uiKitTheme`: the playground's look and CopilotKit's library look, light
  and dark, with colour, radius, shadow and type tokens, and
  `A2uiKitTheme.fromColorScheme` for Material apps.
- `tool/check_upstream.dart` reports drift from the live playground catalog.
