<p align="center"><img width="150" height="150" src="https://data-star.dev/static/images/rocket-512x512.png"></p>

# Datastar Smalltalk SDK

[![CI](https://github.com/wedow/datastar-smalltalk/actions/workflows/ci.yml/badge.svg)](https://github.com/wedow/datastar-smalltalk/actions/workflows/ci.yml)

Portable Smalltalk SDK for [Datastar](https://data-star.dev/) v1, built around a transport-agnostic pure ANSI Smalltalk core (`Datastar`) and generated dialect packages from one canonical Tonel source.

Live example: [starmaster.wedow.dev](https://starmaster.wedow.dev/) (Smalltalk port of [StarMaster](https://github.com/aerojeyenth/StarMaster) / [NextFaster](https://github.com/ethanniser/NextFaster)).

## Features

- Full Datastar v1 SSE wire encoding (`patchElements`, `patchSignals`, `removeElements`, `executeScript`) with `eventId`, `retryDuration`, `selector`, all 8 `mode` values (`outer`, `inner`, `replace`, `prepend`, `append`, `before`, `after`, `remove`), `useViewTransition`, `viewTransitionSelector`, `namespace` (`html`, `svg`, `mathml`), and `onlyIfMissing`.
- Strict CR/LF/CRLF line splitting and header/option line-break rejection against SSE field injection.
- Transport-agnostic `readSignals` extraction for `GET`/`DELETE` (UTF-8 percent-decoded query strings or parsed dictionaries) and `POST`/`PUT`/`PATCH` request bodies via a pluggable JSON parser hook.
- Optional Pharo Zinc HTTP/SSE adapter (`DatastarZinc`, `DatastarZnStreamingEntity`, `DatastarZnStream`) with thread-safe UTF-8 streaming, immediate per-event flush, and `STONJSON` signal parsing.

## Installation

### Pharo (Metacello)

Core + SUnit tests:

```smalltalk
Metacello new
	baseline: 'Datastar';
	repository: 'github://wedow/datastar-smalltalk:main/src';
	load.
```

Include the Zinc HTTP/SSE adapter (`Datastar-Zinc`):

```smalltalk
Metacello new
	baseline: 'Datastar';
	repository: 'github://wedow/datastar-smalltalk:main/src';
	load: #('Core' 'Zinc').
```

### Cuis

Place `cuis/Datastar.pck.st` (and optionally `cuis/DatastarTests.pck.st`) on your package path and run:

```smalltalk
Feature require: 'Datastar'.
```

Or install directly:

```smalltalk
CodePackageFile installPackage: 'path/to/cuis/Datastar.pck.st' asFileEntry.
```

### Squeak

Load via Metacello (`'default'`) or file in `squeak/Datastar.st` (and `squeak/DatastarTests.st`).

### GemStone/S

With Rowan, load the core `'default'` group from `src/` (Tonel). For classic GsDevKit/Metacello without Tonel, export a FileTree copy and load from it:

```bash
python3 scripts/generate.py --filetree filetree
```

```smalltalk
Metacello new
	baseline: 'Datastar';
	repository: 'filetree:///path/to/datastar-smalltalk/filetree';
	load.
```

### ANSI Smalltalk (SIF 1.0)

File in `ansi/Datastar.st` (and `ansi/DatastarTests.st` with SUnit loaded). Compatible with ANSI SIF 1.0 Smalltalks, and portable to VA Smalltalk (VAST), Cincom VisualWorks, and Glamorous Toolkit (Pharo baseline).

## Usage

### Pure Stream SSE Encoding

```smalltalk
sseText := Datastar streamContents: [ :sse |
	sse
		patchElements: '<div id="feed"><span>Hello</span></div>'
		options: (Dictionary new
			at: #selector put: '#feed';
			at: #mode put: #inner;
			at: #useViewTransition put: true;
			at: #viewTransitionSelector put: '#main';
			at: #eventId put: '123';
			at: #retryDuration put: 2000;
			yourself).
	sse
		patchSignals: '{"count":1}'
		options: (Dictionary new
			at: #onlyIfMissing put: true;
			yourself).
	sse executeScript: 'console.log("ready")'.
	sse removeElements: '#banner' ].
```

### Reading Signals (Pluggable JSON Parser)

Configure a parser once (or pass it explicitly per call):

```smalltalk
Datastar jsonParser: [ :json | MyJsonParser parse: json ].

signals := Datastar
	readSignalsForMethod: 'GET'
	query: 'datastar=%7B%22count%22%3A1%7D'
	body: nil.
```

### Pharo Zinc Adapter

```smalltalk
"Serve SSE response (sets text/event-stream, no-cache, chunked, keep-alive)"
delegate map: 'sse' to: [ :request |
	| signals |
	signals := DatastarZinc readSignalsFrom: request.
	DatastarZinc sseResponseFor: request do: [ :sse |
		sse patchElements: '<div id="out">ok</div>' ] ].
```

## Dialect Compatibility

`Datastar` operates exclusively on ANSI Smalltalk `String` / `Character` / `WriteStream` / `ReadStream` protocols and avoids dialect-specific assumptions such as `utf8Encoded`, `basicAt:`, or `String with:` on code points above 255 (which Cuis restricts to Latin-1). Concrete HTTP adapters own UTF-8 byte encoding and socket flushing.

Generated outputs under `ansi/`, `cuis/`, and `squeak/` are produced deterministically from `src/Datastar/` and `src/Datastar-Tests/`:

```bash
python3 scripts/generate.py          # regenerate dialect files
python3 scripts/generate.py --check  # fail if generated files drifted
```

## Examples

A Pharo Zinc Hello World example matching the official Datastar SDK demo lives at [examples/hello-world.st](examples/hello-world.st). After loading `#('Core' 'Zinc')` via Metacello, run it to serve on `http://localhost:1337`:

```smalltalk
'examples/hello-world.st' asFileReference readStreamDo: [ :stream |
	Smalltalk compiler evaluate: stream contents ].
```

## Testing

```bash
python3 scripts/generate.py --check
bash scripts/test-ansi.sh
bash scripts/test-cuis.sh
bash scripts/test-sdk.sh
```

`scripts/test-sdk.sh` boots `DatastarZincSdkTestServer` on Pharo and runs the official [Datastar SDK conformance suite](https://github.com/starfederation/datastar/tree/develop/sdk/tests) (`datastar-sdk-tests`).

CI runs `scripts/generate.py --check`, headless Cuis, `SDK Conformance` (`datastar-sdk-tests`), and `smalltalkCI` across Pharo 12, Pharo 13, Pharo 14, Squeak 6.0, and GemStone/S 3.7.

## License

MIT
