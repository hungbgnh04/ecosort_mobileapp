# AGENTS.md

## Command rules

Do not run long-lived or interactive Flutter commands.

Never run:

* flutter run
* flutter emulators
* flutter devices without timeout
* dart run build\_runner watch
* npm run dev
* any watch/server command

When running Flutter/Dart commands, always use timeout.

Use:

* timeout 120s flutter analyze
* timeout 180s flutter test
* timeout 180s flutter pub get
* timeout 120s dart analyze

If a command reaches timeout:

1. Stop it.
2. Report that it timed out.
3. Show last 50 lines of output.
4. Do not retry more than once.

Prefer static checks:

* flutter analyze
* dart analyze
* flutter test

Do not use flutter run for verification.
Ask user to run app manually if runtime verification is needed.

## Flutter/Dart command rules on Windows



Do not use Start-Job for flutter/dart commands.



Use Start-Process with:

\- RedirectStandardOutput

\- RedirectStandardError

\- PassThru

\- WaitForExit(timeout)

\- taskkill /PID <pid> /T /F on timeout



Never run:

\- flutter run

\- flutter test without narrowing when project is unstable

\- dart run build\_runner watch

\- any watch/server command



Prefer:

\- dart analyze lib test

\- flutter analyze --no-pub



For Flutter analyze:

\- Use flutter analyze --no-pub first.

\- Do not run flutter pub get unless dependency check is required.

\- If command times out, kill process tree and show last 80 log lines.

