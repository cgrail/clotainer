import Foundation

extension ProjectTask {
    /// Builds the worktree and runs its unit tests when Claude Code says that the task is ready. It is the `Stop` hook, so it runs
    /// in the sandbox of the worktree. The results in `build` and `tests` are 0 or 1, from the exit codes of the commands, and the one
    /// in `coverage.txt` comes from the coverage file of the test tool: Claude reports none of them. `stopped` comes last, because it
    /// ends the work on the task. The commands are the ones of `ProjectActions`. They are in the script, because Claude can add the first tests.
    static func checkScript(build: Bool, tests: Bool) -> String {
        "build=\(build ? "1" : "")\ntests=\(tests ? "1" : "")\n" + checks
    }

    private static let checks = #"""
        d="$CLAUDE_PROJECT_DIR/\#(folderName)"
        trap 'echo stopped > "$d/state"' EXIT
        trap 'exit 1' HUP INT TERM
        rm -rf "$d/build" "$d/tests" "$d/checks.log" "$d/coverage.txt" "$d/coverage" "$d/lcov"
        grep -q '"status" *: *"ready"' "$d/report.json" 2>/dev/null || exit 0
        cd "$CLAUDE_PROJECT_DIR" || exit 0
        echo checking > "$d/state"
        exec < /dev/null > "$d/checks.log" 2>&1
        # Without it, some test tools wait for changes and do not end.
        export CI=true
        # pytest writes this file into the worktree, and a merge would commit it.
        export COVERAGE_FILE="$d/coverage/data"

        # run build|tests COMMAND: writes the result. A tool that is not installed says nothing about the project.
        run() {
            kind=$1
            shift
            echo "$ $*"
            "$@"
            code=$?
            [ $code = 126 ] || [ $code = 127 ] && return
            [ $code = 0 ] || code=1
            # A failure in one folder stays.
            [ "$(cat "$d/$kind" 2>/dev/null)" = 1 ] || echo $code > "$d/$kind"
        }

        # The tests of a project that does not build say nothing new.
        wants_tests() { [ -n "$tests" ] && [ "$(cat "$d/build" 2>/dev/null)" != 1 ]; }

        # In the Mac sandbox, Swift cannot start its own sandbox, and Xcode cannot build.
        in_mac_sandbox() { command -v sandbox-exec > /dev/null && ! sandbox-exec -p '(version 1)(allow default)' true; }

        has_script() { grep -q "\"$1\" *:" package.json; }

        # pytest ends with 5 when it finds no tests.
        run_pytest() {
            $python -m pytest "$@"
            code=$?
            [ $code = 5 ] && return 127
            return $code
        }

        has_java_tests() { find . -path '*/src/test/*' 2>/dev/null | grep -q .; }

        # Checks the current folder, if it has a project.
        check() {
            rm -rf "$d/coverage"
            mkdir -p "$d/coverage"
            set --
            if [ -f package.json ]; then
                tool=npm
                [ -f yarn.lock ] && tool=yarn
                [ -f bun.lock ] || [ -f bun.lockb ] && tool=bun
                [ -f pnpm-lock.yaml ] && tool=pnpm
                [ -n "$build" ] && has_script build && run build $tool run build
                if wants_tests && has_script test && ! grep -q 'no test specified' package.json; then
                    if grep -Eq '"test" *: *"jest[^&|;"]*"' package.json; then
                        set -- --coverage --coverageReporters=lcov "--coverageDirectory=$d/coverage"
                    elif grep -Eq '"test" *: *"vitest[^&|;"]*"' package.json && ls -d node_modules/@vitest/coverage-* > /dev/null 2>&1; then
                        set -- --coverage.enabled --coverage.reporter=lcov "--coverage.reportsDirectory=$d/coverage"
                    fi
                    [ $tool = npm ] && [ $# -gt 0 ] && set -- -- "$@"
                    run tests $tool run test "$@"
                    # A project can also write its own file.
                    [ ! -f "$d/coverage/lcov.info" ] && [ coverage/lcov.info -nt "$d/state" ] && cat coverage/lcov.info >> "$d/lcov"
                fi
            elif [ -f Package.swift ]; then
                in_mac_sandbox && set -- --disable-sandbox
                [ -d Tests ] && [ -n "$tests" ] && set -- --enable-code-coverage "$@"
                if [ -n "$build" ]; then
                    # With the tests, so that `swift test` does not compile the package again.
                    if [ "$1" = --enable-code-coverage ]; then run build swift build --build-tests "$@"; else run build swift build "$@"; fi
                fi
                if [ -d Tests ] && wants_tests; then
                    run tests swift test "$@"
                    bin=$(swift build --show-bin-path "$@")
                    for file in "$bin"/*.xctest; do
                        [ -d "$file" ] && file="$file/Contents/MacOS/$(basename "$file" .xctest)"
                        $(command -v xcrun) llvm-cov export -format=lcov "-instr-profile=$bin/codecov/default.profdata" \
                            '-ignore-filename-regex=/(\.build|Tests)/' "$file" >> "$d/lcov"
                    done
                fi
            elif [ -f pyproject.toml ] || [ -f requirements.txt ] || [ -f manage.py ]; then
                python=python3
                [ -x .venv/bin/python ] && python=.venv/bin/python
                [ -f poetry.lock ] && python='poetry run python'
                [ -f uv.lock ] && python='uv run python'
                if ! wants_tests; then
                    :
                elif [ -f manage.py ]; then
                    run tests $python manage.py test
                elif $python -m pytest --version; then
                    $python -m pytest --help | grep -q 'lcov' && set -- --cov "--cov-report=lcov:$d/coverage/lcov.info"
                    run tests run_pytest "$@"
                fi
            elif [ -f pom.xml ]; then
                tool=mvn
                [ -x mvnw ] && tool=./mvnw
                [ -n "$build" ] && run build $tool -B -DskipTests package
                wants_tests && has_java_tests && run tests $tool -B test
            elif [ -f build.gradle ] || [ -f build.gradle.kts ]; then
                tool=gradle
                [ -x gradlew ] && tool=./gradlew
                [ -n "$build" ] && run build $tool assemble
                wants_tests && has_java_tests && run tests $tool test
            elif [ -n "$build" ] && ls -d ./*.xcodeproj > /dev/null 2>&1 && command -v xcodebuild > /dev/null && ! in_mac_sandbox; then
                set -- ./*.xcodeproj
                # The first shared scheme. A project without one has a scheme with its own name.
                scheme=$(ls "$1/xcshareddata/xcschemes" 2>/dev/null | grep '\.xcscheme$' | head -n 1)
                [ -n "$scheme" ] || scheme=$(basename "$1" .xcodeproj)
                run build xcodebuild -quiet -project "$1" -scheme "${scheme%.xcscheme}" CODE_SIGNING_ALLOWED=NO build
            fi
            [ -f "$d/coverage/lcov.info" ] && cat "$d/coverage/lcov.info" >> "$d/lcov"
        }

        check
        # The subfolders and the makefile give only the results that are still missing.
        [ -f "$d/build" ] && build=
        [ -f "$d/tests" ] && tests=
        if [ -n "$build$tests" ]; then
            for folder in */; do
                case $folder in node_modules/|build/|dist/|out/|target/|vendor/|venv/|Pods/) continue ;; esac
                [ -d "$folder" ] && [ ! -L "${folder%/}" ] && cd "$folder" || continue
                check
                cd "$CLAUDE_PROJECT_DIR"
            done
        fi
        [ -n "$build" ] && [ ! -f "$d/build" ] && grep -q '^build *:' GNUmakefile makefile Makefile 2>/dev/null && run build make build
        wants_tests && [ ! -f "$d/tests" ] && grep -q '^test *:' GNUmakefile makefile Makefile 2>/dev/null && run tests make test
        # The app reads a number with a point, in each language of the Mac.
        [ -f "$d/lcov" ] && LC_ALL=C awk -F: '/^LF:/ { all += $2 } /^LH:/ { hit += $2 } END { if (all) printf "%.1f\n", 100 * hit / all }' "$d/lcov" > "$d/coverage.txt"
        exit 0
        """#
}
