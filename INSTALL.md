# Installing Untold Engine Skills

## Getting the latest release

Skills are published as a zip attached to GitHub Releases on [untoldengine/UntoldEngineSkills](https://github.com/untoldengine/UntoldEngineSkills). Grab the newest one with:

```
gh release download --repo untoldengine/UntoldEngineSkills --pattern "*.zip"
```

(or download it from the repo's Releases page in the browser). This always gets you the current version — no need to track version numbers yourself. Then follow the steps below to install it.

1. **Download** `untold-engine-skills-vX.Y.Z.zip` (from the release) and unzip it.
2. **Locate your project's root folder** — the same folder that contains your `Package.swift` (e.g. `~/Downloads/MyGame`).
3. **Create a `.claude/skills` folder** inside your project if it doesn't already exist:
   ```
   mkdir -p ~/Downloads/MyGame/.claude/skills
   ```
4. **Copy the contents of the unzipped `skills/` folder** into that directory:
   ```
   cp -R untold-engine-skills-vX.Y.Z/skills/. ~/Downloads/MyGame/.claude/skills/
   ```
   When done, you should have:
   ```
   MyGame/
   └── .claude/
       └── skills/
           ├── untold-entity-scene/
           ├── untold-new-project/
           ├── untold-physics/
           └── ... (all skill folders)
   ```
5. **Copy `CLAUDE.untoldengine.md` into your project root**, next to `Package.swift`:
   ```
   cp untold-engine-skills-vX.Y.Z/CLAUDE.untoldengine.md ~/Downloads/MyGame/
   ```
6. **Merge it into your project's own `CLAUDE.md`.** If your project doesn't have a `CLAUDE.md` yet, you can just rename `CLAUDE.untoldengine.md` to `CLAUDE.md`. If you already have one, don't overwrite it — instead add a line near the top referencing it, for example:
   ```
   @CLAUDE.untoldengine.md
   ```
   (or copy/merge the relevant sections in by hand). This file is deliberately not named `CLAUDE.md` in the zip so it never silently overwrites a project's existing instructions.
7. **Restart or reopen Claude Code** in your project directory. It will automatically discover the skills under `.claude/skills/` and use them when relevant (e.g. "add a cube to the scene" or "set up a Vision Pro immersive space").
