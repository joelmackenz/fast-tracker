# FastTracker

A small card that shows one app's progress as coloured bars.

- `powershell/` is the Windows desktop widget. It needs nothing installed.
- `web/` is the same card for a web page, written in TypeScript. A page shows it with `<fast-tracker-card>`.
- `sample-data/` holds the example progress data, used by both.

## Use the Windows widget

- Double-click `powershell/Start-Widget.vbs` to open it.
- Drag it anywhere. It reopens where you left it.
- Click the gear to choose bar colours, set the app name and link, or turn on "Start with Windows".
- The "Go to" button opens the app link in your browser. If no link is set, it opens the settings.
- The dot is green when the data can be read. When it is red, hover over it to see why.

The bars come from `sample-data/progress.json`. Edit and save that file, and the widget updates.

## Add another app to the Windows widget

Do this inside the `powershell` folder.

1. Create a `data` folder and add a data file there with the same layout as `sample-data/progress.json`. Git ignores this folder, so your real data stays private. Give every group and bar an `id` that stays the same, because colours are saved against it.
2. Copy `apps/demo.json` to `apps/my-app.json`, then set its `name` and `source` (such as `data/my-app.json`). Git ignores this file too.
3. Run `wscript Start-Widget.vbs my-app`.

## Work on the web version

In the `web` folder, run `npm install` once, then `npm run dev` to open it or `npm run build` to check and build it. It has no "Start with Windows" setting, and the example data is built in, so changes to `sample-data/progress.json` need a new build.

## Not built yet

Connecting to real online apps. Each app will need an address that returns this same data, and a way to tell the widget when it changes.
