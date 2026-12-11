# Mobile symbols

## Twemoji

The `twemoji-public/twemoji/72x72/` assets and generated map are pinned to
[jdecked/twemoji 17.0.3](https://github.com/jdecked/twemoji/releases/tag/v17.0.3).
The 4,007 included PNGs are the upstream 72×72 Emoji artwork; the legacy
private-use glyph and Taiwan flag sequence are excluded. Upstream JavaScript
code is MIT licensed and artwork is CC BY 4.0. See
`twemoji-licenses/LICENSE-MIT.txt` and
`twemoji-licenses/LICENSE-CC-BY-4.0.txt` for the full license texts and
`twemoji-licenses/ATTRIBUTION.md` for the required artwork attribution.

Regenerate the shared Web manifest and Flutter map after changing the pinned
asset set with `node tool/generate_twemoji_manifest.mjs` from
`packages/ui_kit`. The Web build copies the same directory into its static
asset tree; Flutter bundles it through `pubspec.yaml`.

`assets/icons/` primarily uses [ReIcon](https://github.com/dqev/reicon) Outline SVGs on a 24×24 grid.
Files were sourced from ReIcon's `data/icon-data.json` at commit
`18819b023cc91280e6b89dd5dc05ff8ecbb3f987`; its license is
[LICENSE-reicon.txt](LICENSE-reicon.txt). `GfSymbol` renders them at the requested
size and tints monochrome artwork with the current theme. Use about 16px for
compact inline marks, 20–24px for actions, and 24px for navigation; keep touch targets at
least 44×44 logical pixels. The bottom navigation and wide rail use matching
Outline and Filled ReIcon weights for inactive and active destinations.
ReIcon credits [Solar Icons](https://solar-icons.vercel.app/) elements under
CC BY 4.0 in its upstream README.

Existing local asset names remain stable for callers. The following names map
to differently named ReIcon glyphs; other ReIcon assets use the same name:

| Local name | ReIcon name | Local name | ReIcon name |
| --- | --- | --- | --- |
| `check-check` | `check-read` | `circle-alert` | `alert-circle` |
| `circle-check` | `check-circle` | `circle-help` | `help-circle` |
| `circle-user-round` | `user-circle` | `corner-down-left` | `reply` |
| `ellipsis` | `more-h` | `external-link` | `arrow-up-right-square` |
| `flag` | `flag4` | `pin` | `thumbtack` |
| `grip-vertical` | `reorder` | `heading` | `text-square` |
| `id-card` | `user-id` | `image-off` | `gallery-slash` |
| `info` | `info-circle` | `key-round` | `key` |
| `languages` | `language` | `layout-grid` | `grid` |
| `list-ordered` | `ordered-list` | `log-out` | `logout` |
| `mail` | `envelope` | `quote` | `quote-down` |
| `redo-2` | `redo` | `refresh-cw` | `refresh` |
| `share-2` | `share` | `sliders-horizontal` | `slider-horizontal` |
| `smartphone` | `mobile` | `smile` | `face-smile` |
| `square-pen` | `pen-square` | `trash-2` | `trash` |
| `type` | `text` | `undo-2` | `undo` |
| `university` | `building` | `user-round-check` | `user-check` |
| `user-round-plus` | `user-add` | `user-round` | `user` |
| `users-round` | `users` | `message-circle` | `chat` |

The `-filled` suffix selects the Filled weight of the same mapped icon.
`gallery-duotone` layers the ReIcon Gallery Filled shape at low opacity behind
the matching Outline strokes for the short-post image picker.
`settings-duotone` applies the same layering to ReIcon Settings for the
timetable options action on its tinted glass capsule.
`keyboard-hide` places the ReIcon Keyboard Outline, scaled to 80%, above a
small ReIcon Chevron Down stroke of matching weight: the platform hide-keyboard
sign. The pair starts level with the plain keyboard and is optically centred, so
it sits at the same height as its toolbar neighbours. ReIcon has no dismiss
glyph, and the plain `keyboard` asset stays reserved for switching back to the
software keyboard, so the two actions never share a symbol.
The `circle`, `circle-dot`, `repeat-2`, and `strikethrough` assets remain control glyphs
because ReIcon has no matching radio, repost, or strikethrough symbol; see
[LICENSE-lucide.txt](LICENSE-lucide.txt). Provider and social brand marks
(`bilibili`, `github`, `google`, `linkedin`, `twitter`, `weibo`, `zhihu`)
retain their artwork. Google and GitHub retain the approved Figma marks; the
other brand assets keep their [Simple Icons license](LICENSE-simple-icons.txt).
Google keeps its original colors. Interactive wrappers provide accessible
names; SVGs are decorative.
