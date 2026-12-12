#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(CDPATH= cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VM="${SMALLTALK_VM:-/opt/smalltalk/releases/current/vm}"
SEED="${SMALLTALK_SEED:-/opt/smalltalk/releases/current/seed}"
SUNIT_PATH="${SMALLTALK_SUNIT:-/home/greg/p/smalltalk/library/SUnit.st}"
STORE="$REPO_ROOT/.ansi-test-store"

cleanup() {
  rm -rf "$STORE"
}
trap cleanup EXIT

rm -rf "$STORE"
cp -a "$SEED" "$STORE"

LOAD_OUT="$("$VM" --store "$STORE" --eval "
  | req msg |
  Smalltalk removeKey: #Datastar ifAbsent: [nil].
  #('$SUNIT_PATH' '$REPO_ROOT/ansi/Datastar.st' '$REPO_ROOT/ansi/DatastarTests.st') do: [:path |
    req := FileInRequest new path: path; load.
    req result = 0 ifFalse: [
      msg := req diagnostic ifNil: [req message ifNil: ['unknown load error']].
      ('LOAD FAILED: ' , path , ' (' , req result printString , ') ' , msg asString) writeErrorLine.
      Error signal: 'FileIn failed' ] ].
  0")"
test "$LOAD_OUT" = "0"

TEST_OUT="$("$VM" --store "$STORE" --eval "
  | result |
  result := DatastarTest suite run.
  ('ANSI SUnit: passed=' , result passedCount printString
    , ' failures=' , result failureCount printString
    , ' errors=' , result errorCount printString) writeErrorLine.
  result failures do: [:entry |
    ('FAILURE: ' , entry first selector asString , ' -> ' , entry second description) writeErrorLine ].
  result errors do: [:entry |
    ('ERROR: ' , entry first selector asString , ' -> ' , entry second description) writeErrorLine ].
  (result passedCount > 0 and: [result failureCount = 0 and: [result errorCount = 0]])
    ifFalse: [Error signal: 'DatastarTest failed'].
  0")"
test "$TEST_OUT" = "0"
