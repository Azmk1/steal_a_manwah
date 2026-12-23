# React Lua (jsdotlua/react-lua)

- URL: https://github.com/jsdotlua/react-lua
- Licence: MIT
- What it does: Luau translation of React 17 for Roblox UI: components, hooks, declarative trees and a Jest-based test setup; installable from Wally as `react`.
- Verdict: keep
- Tested: 2026-12-23 - shallow clone; MIT `LICENSE`, README and Wally/project layout checked. Not executed: the library needs Roblox APIs, so it was not run headless here.
- Use: Add `react` from Wally (see `wally.toml`), then render UI components from a LocalScript.
- Reach for it when: A large menu system needs components and hooks; for the current HUD the plain builder plus `GuiTheme` stays lighter on phones.
