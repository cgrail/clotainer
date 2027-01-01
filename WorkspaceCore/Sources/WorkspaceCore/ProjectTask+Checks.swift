import Foundation

extension ProjectTask {
    /// Runs the unit tests of the worktree when Claude Code says that the task is ready. It is the `Stop` hook, so it runs in
    /// the sandbox of the worktree. The result in `tests` is the exit code of the tests, and the one in `coverage.txt` comes
    /// from the coverage file of the test tool: Claude reports neither of them. `stopped` comes last, because it ends the work on the task.
    /// The commands are the ones of `ProjectActions`. They are in the script, because Claude can add the first tests of a project.
    static let testScript = #"""
        d="$CLAUDE_PROJECT_DIR/\#(folderName)"
        trap 'echo stopped > "$d/state"' EXIT
        trap 'exit 1' HUP INT TERM
        rm -rf "$d/tests" "$d/tests.log" "$d/coverage.txt" "$d/coverage" "$d/lcov"
        grep -q '"status" *: *"ready"' "$d/report.json" 2>/dev/null || exit 0
        cd "$CLAUDE_PROJECT_DIR" || exit 0
        echo testing > "$d/state"
        exec < /dev/null > "$d/tests.log" 2>&1
        # Without it, some test tools wait for changes and do not end.
        export CI=true
        # pytest writes this file into the worktree, and a merge would commit it.
        export COVERAGE_FILE="$d/coverage/data"
        ran= failed=0

        # A tool that is not installed says nothing about the tests.
        run() {
            echo "$ $*"
            "$@"
            case $? in 0) ran=1 ;; 126|127) ;; *) ran=1 failed=1 ;; esac
        }

        # pytest ends with 5 when it finds no tests.
        run_pytest() {
            $python -m pytest "$@"
            code=$?
            [ $code = 5 ] && return 127
            return $code
        }

        has_java_tests() { find . -path '*/src/test/*' 2>/dev/null | grep -q .; }

        # Runs the tests of the current folder, if it has some.
        check() {
            rm -rf "$d/coverage"
            mkdir -p "$d/coverage"
            set --
            if [ -f package.json ] && grep -q '"test" *:' package.json && ! grep -q 'no test specified' package.json; then
                tool=npm
                [ -f yarn.lock ] && tool=yarn
                [ -f bun.lock ] || [ -f bun.lockb ] && tool=bun
                [ -f pnpm-lock.yaml ] && tool=pnpm
                if grep -Eq '"test" *: *"jest[^&|;"]*"' package.json; then
                    set -- --coverage --coverageReporters=lcov "--coverageDirectory=$d/coverage"
                elif grep -Eq '"test" *: *"vitest[^&|;"]*"' package.json && ls -d node_modules/@vitest/coverage-* > /dev/null 2>&1; then
                    set -- --coverage.enabled --coverage.reporter=lcov "--coverage.reportsDirectory=$d/coverage"
                fi
                [ $tool = npm ] && [ $# -gt 0 ] && set -- -- "$@"
                run $tool run test "$@"
                # A project can also write its own file.
                [ ! -f "$d/coverage/lcov.info" ] && [ coverage/lcov.info -nt "$d/state" ] && cat coverage/lcov.info >> "$d/lcov"
            elif [ -f Package.swift ] && [ -d Tests ]; then
                # Swift cannot start its own sandbox in the Mac sandbox.
                command -v sandbox-exec > /dev/null && ! sandbox-exec -p '(version 1)(allow default)' true && set -- --disable-sandbox
                run swift test --enable-code-coverage "$@"
                bin=$(swift build --show-bin-path "$@")
                for file in "$bin"/*.xctest; do
                    [ -d "$file" ] && file="$file/Contents/MacOS/$(basename "$file" .xctest)"
                    $(command -v xcrun) llvm-cov export -format=lcov "-instr-profile=$bin/codecov/default.profdata" \
                        '-ignore-filename-regex=/(\.build|Tests)/' "$file" >> "$d/lcov"
                done
            elif [ -f pyproject.toml ] || [ -f requirements.txt ] || [ -f manage.py ]; then
                python=python3
                [ -x .venv/bin/python ] && python=.venv/bin/python
                [ -f poetry.lock ] && python='poetry run python'
                [ -f uv.lock ] && python='uv run python'
                if [ -f manage.py ]; then
                    run $python manage.py test
                elif $python -m pytest --version; then
                    $python -m pytest --help | grep -q 'lcov' && set -- --cov "--cov-report=lcov:$d/coverage/lcov.info"
                    run run_pytest "$@"
                fi
            elif [ -f pom.xml ] && has_java_tests; then
                if [ -x mvnw ]; then run ./mvnw -B test; else run mvn -B test; fi
            elif { [ -f build.gradle ] || [ -f build.gradle.kts ]; } && has_java_tests; then
                if [ -x gradlew ]; then run ./gradlew test; else run gradle test; fi
            fi
            [ -f "$d/coverage/lcov.info" ] && cat "$d/coverage/lcov.info" >> "$d/lcov"
        }

        check
        if [ -z "$ran" ]; then
            for folder in */; do
                case $folder in node_modules/|build/|dist/|out/|target/|vendor/|venv/|Pods/) continue ;; esac
                [ -L "${folder%/}" ] || ! cd "$folder" || { check; cd "$CLAUDE_PROJECT_DIR"; }
            done
        fi
        [ -z "$ran" ] && grep -q '^test *:' GNUmakefile makefile Makefile 2>/dev/null && run make test
        [ -n "$ran" ] && echo $failed > "$d/tests"
        # The app reads a number with a point, in each language of the Mac.
        [ -f "$d/lcov" ] && LC_ALL=C awk -F: '/^LF:/ { all += $2 } /^LH:/ { hit += $2 } END { if (all) printf "%.1f\n", 100 * hit / all }' "$d/lcov" > "$d/coverage.txt"
        exit 0
        """#
}
