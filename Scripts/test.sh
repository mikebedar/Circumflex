#!/bin/zsh
# Runs the package's tests in the iOS Simulator.
#
#   Scripts/test.sh                              every test, on the default simulator
#   Scripts/test.sh RunaroundTests               only the suites named, by the names of their types
#   CIRCUMFLEX_SIM=<udid or name> Scripts/test.sh
#   CIRCUMFLEX_DERIVED=<folder> Scripts/test.sh  where the build goes (default .build/xcode)
#   CIRCUMFLEX_PROOFS=<folder> Scripts/test.sh   saves pictures of the pages that tests draw
#   CIRCUMFLEX_LONG=1 Scripts/test.sh            thousands more random pages, which takes a long time
#   CIRCUMFLEX_LONG=1 CIRCUMFLEX_SEEDS=61-90 Scripts/test.sh MovingAcceptance    some that nobody has tried yet
set -o pipefail
if [[ $1 == -* ]]; then sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit; fi
cd "${0:A:h}/.."
sim=${CIRCUMFLEX_SIM:-"iPad Pro 11-inch (M5)"}
derived=${CIRCUMFLEX_DERIVED:-.build/xcode}
if [[ $sim == *-*-*-*-* ]]; then destination="platform=iOS Simulator,id=$sim"; else destination="platform=iOS Simulator,name=$sim"; fi
[[ -n $CIRCUMFLEX_PROOFS ]] && export TEST_RUNNER_CIRCUMFLEX_PROOFS=$CIRCUMFLEX_PROOFS
[[ -n $CIRCUMFLEX_LONG ]] && export TEST_RUNNER_CIRCUMFLEX_LONG=$CIRCUMFLEX_LONG
[[ -n $CIRCUMFLEX_SEEDS ]] && export TEST_RUNNER_CIRCUMFLEX_SEEDS=$CIRCUMFLEX_SEEDS
only=()
for name in "$@"; do only+=("-only-testing:CircumflexTests/$name"); done
mkdir -p "$derived"
xcodebuild test -scheme Circumflex -destination "$destination" -derivedDataPath "$derived" \
    -skipPackagePluginValidation -collect-test-diagnostics never "${only[@]}" 2>&1 | tee "$derived.log" | \
    grep -E "(^| )error:|warning: (var|unused|unre)|✘|✔ Suite|✔ Test run|✘ Test run|recorded an issue|\*\* |Testing failed|BUILD FAILED|crashed" | \
    grep -v "Metadata extraction skipped"
