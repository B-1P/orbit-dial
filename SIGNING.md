# Local signing

For a one-off build in a fresh checkout, use `ORBIT_SIGN_IDENTITY=- ./build.sh`. The resulting ad hoc signature can require fresh Accessibility approval after an update.

For repeat builds, choose a code-signing identity in your login keychain. Use `security find-identity -p codesigning` to find the 40-character certificate fingerprint. Save the fingerprint alone on one line in `.signing-identity` or supply it via `ORBIT_SIGN_IDENTITY`. The local file takes precedence and is ignored by Git. Keep the private key in the keychain.

Run `./build.sh` with the keychain unlocked. The script checks the bundle identifier and the pinned certificate for both architectures. It stops if the configured identity is missing. Install the signed bundle with Orbit quit.

To check whether an update meets the previous copy’s designated requirement, run these commands from the project directory. Adjust the installed path if necessary.

```bash
previous=$(codesign -d -r- "$HOME/Applications/Orbit Dial.app" 2>&1 | sed -n 's/^designated => //p')
test -n "$previous" && codesign --verify --strict --all-architectures --verbose=2 -R="$previous" "Orbit Dial.app"
```

The release uses a self-signed local certificate. It does not provide Apple Developer ID signing or notarization. Switching between a release and your own build may require granting permissions again.
