// What the build puts in. scripts/build.sh replaces this file with its own
// copy (see there); this one is what a plain `swiftc`/`swift build` gets.
//   friendsServer: the friends server (https only in a release build).
//                  Empty: the friends menu says "준비 중" and the app never
//                  touches the network.
//   dev:           a developer build (http://127.0.0.1 allowed, -dev zip).
enum BuildConfig {
    static let friendsServer = "https://snowman-friends.ggomdirak.workers.dev"
    static let dev = false
}
