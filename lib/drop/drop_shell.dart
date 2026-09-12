// Conditional export: use desktop implementation on dart:io (non-web),
// fall back to stub on web or when dart.library.html is present.
//
// Unfortunately dart's conditional exports can't distinguish desktop vs
// mobile at compile time (both use dart:io). We therefore use the desktop
// implementation everywhere dart:io is available and rely on a runtime
// Platform check inside drop_shell_desktop.dart to gate the DropTarget.
//
// On web (dart:html) we use the stub.
export 'drop_shell_stub.dart'
    if (dart.library.io) 'drop_shell_desktop.dart';
