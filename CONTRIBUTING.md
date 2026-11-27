# Contributing

This is a hobby project, released as is. Issues and pull requests are welcome, but answers may be slow.

- **No game content, ever.** Never commit, attach or link a disc image, the game's `default.xbe`, game data, music,
  video, a built `.ipa`, or code generated from the game (`port/src/recomp/gen/`). Issues or pull requests with any of
  that are closed.
- **No new downloads in the app.** The app must not fetch anything at run time. Build-time downloads belong in
  `make_ipa.sh`, at an exact version and checked by sha256.
- **Test before you send.** Build with `./make_ipa.sh` from your own disc, play the part you changed on an iPhone, and
  say in the pull request what you tested and on which phone.
- **One change per pull request**, with a clear description.

Contributions are licensed under the GPL-3.0-only, like the rest of the project ([LICENSE](LICENSE)); the files in
`xboxrecomp/` keep their own licences. You keep the copyright of your contribution.
