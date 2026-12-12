#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(CDPATH= cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CUIS_ROOT="${CUIS_ROOT:-$HOME/.cuis/versions/master}"
CUIS_IMAGE="${CUIS_IMAGE:-$(ls "$CUIS_ROOT"/CuisImage/Cuis[0-9]*.image | head -n 1)}"
CUIS_CHANGES="${CUIS_CHANGES:-${CUIS_IMAGE%.image}.changes}"
CUIS_SOURCES="${CUIS_SOURCES:-$(ls "$CUIS_ROOT"/CuisImage/*.sources | head -n 1)}"
CUIS_VM="${CUIS_VM:-$CUIS_ROOT/CuisVM.app/Contents/Linux-x86_64/squeak}"
WORKDIR="$REPO_ROOT/.cuis-test"

cleanup() {
  rm -rf "$WORKDIR"
}
trap cleanup EXIT

rm -rf "$WORKDIR"
mkdir -p "$WORKDIR"
cp "$CUIS_IMAGE" "$WORKDIR/test.image"
cp "$CUIS_CHANGES" "$WORKDIR/test.changes"
ln -s "$CUIS_SOURCES" "$WORKDIR/$(basename "$CUIS_SOURCES")"

cat >"$WORKDIR/run.st" <<ST
| out suite result exitCode |
out := StdIOWriteStream stdout.
[
	Preferences name: #authorInitials category: #programming value: 'CI'.
	Preferences name: #authorName category: #programming value: 'DatastarCI'.
	CodePackageFile installPackage: '$REPO_ROOT/cuis/Datastar.pck.st' asFileEntry.
	CodePackageFile installPackage: '$REPO_ROOT/cuis/DatastarTests.pck.st' asFileEntry.
	suite := (Smalltalk at: #DatastarTest) buildSuite.
	result := suite run.
	out
		nextPutAll: 'Cuis SUnit: run=';
		nextPutAll: result runCount printString;
		nextPutAll: ' passed=';
		nextPutAll: result passedCount printString;
		nextPutAll: ' failures=';
		nextPutAll: result failureCount printString;
		nextPutAll: ' errors=';
		nextPutAll: result errorCount printString;
		newLine;
		flush.
	result failures do: [ :each |
		out nextPutAll: 'FAILURE: '; nextPutAll: each printString; newLine; flush ].
	result errors do: [ :each |
		out nextPutAll: 'ERROR: '; nextPutAll: each printString; newLine; flush ].
	exitCode := (result passedCount > 0 and: [ result failureCount = 0 and: [ result errorCount = 0 ] ])
		ifTrue: [ 0 ]
		ifFalse: [ 1 ].
	Smalltalk quitPrimitive: exitCode
] on: Error do: [ :ex |
	out nextPutAll: 'CUIS ERROR: '; nextPutAll: ex description; newLine; flush.
	Smalltalk quitPrimitive: 1 ]
ST

(
  cd "$WORKDIR"
  timeout 30 "$CUIS_VM" -vm-sound-null -vm-display-null "$WORKDIR/test.image" -s "$WORKDIR/run.st"
)
