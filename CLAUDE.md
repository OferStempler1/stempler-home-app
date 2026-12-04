# Stempler Home app (KitchenOwl fork)

The family's Android app is `com.stempler.home`. The Flutter code is in `kitchenowl/`, and the work branch is `local/stempler-server`. The server lives in another repo (`~/Projects/family-home`).

## Shipping to the phones

Committing and pushing does **not** reach the phones. A change counts as shipped only once it is published through Shorebird code push. After a change is committed and pushed:

```bash
kitchenowl/scripts/release_android.sh patch
```

- If the script is blocked reading the Keychain, run `shorebird patch android --release-version=<version from pubspec.yaml> --track=stable` inside `kitchenowl/` instead. It does the same thing, using the `shorebird login` credentials.
- This builds a patch from the current code and publishes it. The phones download it the next time the app opens and run it from the launch after that.
- If Shorebird reports native, asset or new-icon changes, a patch can't carry them. Stop and ask the user about a full release (`release_android.sh release`, with a version bump in `pubspec.yaml`).
- To keep changes patchable, use only Material icons already used elsewhere in `lib/`.
- Details are in `kitchenowl/docs/android-updates.he.md`.

## Rules

- Never build or install over the Play Store app `com.tombursch.kitchenowl`.
- The UI is Hebrew-first right-to-left. Use directional APIs (`start`/`end`), never left/right, and check every UI change in RTL.
- Before committing, `flutter analyze` and `flutter test` must pass.
- `android/app/build.gradle.kts` (the debug `.test` suffix) and `android/app/src/debug/AndroidManifest.xml` may carry local-only edits. Never commit them.
- Commit messages start with `local:`.
