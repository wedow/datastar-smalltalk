'From Cuis7.9 [latest update: #8149] on 1 January 2026 at 12:00:00 am'!
'Description Portable ANSI SUnit conformance test suite for Datastar v1 covering the ADR specification, official golden cases, UTF-8 query decoding, and header/option newline injection guards.'!
!provides: 'DatastarTests' 1 0!
!requires: 'Datastar' 1 0 nil!
SystemOrganization addCategory: #DatastarTests!

!classDefinition: #DatastarTest category: #DatastarTests!
TestCase subclass: #DatastarTest
	instanceVariableNames: ''
	classVariableNames: ''
	poolDictionaries: ''
	category: 'DatastarTests'!
!classDefinition: 'DatastarTest class' category: #DatastarTests!
DatastarTest class
	instanceVariableNames: ''!

!DatastarTest commentStamp: 'DS 1/1/2026 00:00' prior: 0!
Portable ANSI SUnit conformance test suite for Datastar v1 covering the ADR
specification, official golden cases, UTF-8 query decoding, and header/option
newline injection guards.!

!DatastarTest methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
cr
	^ String with: Character cr! !

!DatastarTest methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
crlf
	^ String with: Character cr with: Character lf! !

!DatastarTest methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
lf
	^ String with: Character lf! !

!DatastarTest methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
unicodeStringWithCodePoint: anInteger
	| out |
	out := WriteStream on: String new.
	out nextPut: (Character codePoint: anInteger).
	^ out contents! !

!DatastarTest methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
sseFrame: lines
	| out |
	out := WriteStream on: String new.
	lines do: [ :line |
		out nextPutAll: line; nextPut: Character lf ].
	out nextPut: Character lf.
	^ out contents! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testExecuteScriptAssociationAndRawStringAttributes
	| actual expected attrs |
	attrs := OrderedCollection new
		add: ('type' -> 'text/javascript');
		add: ('blocking' -> 'false');
		yourself.
	actual := Datastar streamContents: [ :ds |
		ds executeScript: 'console.log(''hello'');' options: (Dictionary new
			at: #autoRemove put: false;
			at: #attributes put: attrs;
			at: #eventId put: 'event1';
			at: #retryDuration put: 2000;
			yourself) ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'id: event1'
		'retry: 2000'
		'data: selector body'
		'data: mode append'
		'data: elements <script type="text/javascript" blocking="false">console.log(''hello'');</script>').
	self assert: actual = expected.

	actual := Datastar streamContents: [ :ds |
		ds executeScript: 'go()' options: (Dictionary new
			at: #attributes put: #('type="module"' 'defer');
			yourself) ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: selector body'
		'data: mode append'
		'data: elements <script type="module" defer data-effect="el.remove()">go()</script>').
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testExecuteScriptDefaults
	| actual expected |
	actual := Datastar streamContents: [ :ds |
		ds executeScript: 'console.log(''hello'');' ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: selector body'
		'data: mode append'
		'data: elements <script data-effect="el.remove()">console.log(''hello'');</script>').
	self assert: actual = expected.

	actual := Datastar streamContents: [ :ds |
		ds executeScript: 'console.log(''hello'');' options: (Dictionary new
			at: #autoRemove put: true;
			yourself) ].
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testExecuteScriptDictionaryAttributesAndEscaping
	| actual expected attrs |
	attrs := Dictionary new
		at: 'type' put: 'application/javascript';
		at: 'data-meta' put: 'a&b "quoted" <tag>';
		yourself.
	actual := Datastar streamContents: [ :ds |
		ds
			executeScript: 'run();'
			autoRemove: true
			attributes: attrs
			eventId: '123'
			retryDuration: 2000 ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'id: 123'
		'retry: 2000'
		'data: selector body'
		'data: mode append'
		'data: elements <script data-meta="a&amp;b &quot;quoted&quot; &lt;tag&gt;" type="application/javascript" data-effect="el.remove()">run();</script>').
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testExecuteScriptMultilineAndOptions
	| actual expected script |
	script := 'if (true) {' , self lf , '  console.log(''hello'');' , self lf , '}'.
	actual := Datastar streamContents: [ :ds |
		ds executeScript: script ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: selector body'
		'data: mode append'
		'data: elements <script data-effect="el.remove()">if (true) {'
		'data: elements   console.log(''hello'');'
		'data: elements }</script>').
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchElementsAllModes
	#('outer' 'inner' 'replace' 'prepend' 'append' 'before' 'after' 'remove') do: [ :modeName |
		| actual expected expectedLines |
		actual := Datastar streamContents: [ :ds |
			ds patchElements: '<div id="x">ok</div>' mode: modeName asSymbol ].
		expectedLines := OrderedCollection new
			add: 'event: datastar-patch-elements';
			yourself.
		modeName = 'outer' ifFalse: [ expectedLines add: 'data: mode ' , modeName ].
		expectedLines add: 'data: elements <div id="x">ok</div>'.
		expected := self sseFrame: expectedLines.
		self assert: actual = expected ].

	self assert: (Datastar streamContents: [ :ds |
		ds patchElements: '<div id="x">ok</div>' mode: 'append' ]) = (self sseFrame: #(
			'event: datastar-patch-elements'
			'data: mode append'
			'data: elements <div id="x">ok</div>'))! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchElementsAllNamespaces
	| actual expected |
	actual := Datastar streamContents: [ :ds |
		ds patchElements: '<div>ok</div>' mode: #outer selector: nil namespace: #html ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: elements <div>ok</div>').
	self assert: actual = expected.

	actual := Datastar streamContents: [ :ds |
		ds patchElements: '<circle id="c1"/>' mode: #append selector: '#vis' namespace: #svg ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: selector #vis'
		'data: mode append'
		'data: namespace svg'
		'data: elements <circle id="c1"/>').
	self assert: actual = expected.

	actual := Datastar streamContents: [ :ds |
		ds patchElements: '<mi>x</mi>' mode: #outer selector: '#m' namespace: 'mathml' ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: selector #m'
		'data: namespace mathml'
		'data: elements <mi>x</mi>').
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchElementsAllOptions
	| actual expected |
	actual := Datastar streamContents: [ :ds |
		ds patchElements: '<div>Merge</div>' options: (Dictionary new
			at: #eventId put: 'event1';
			at: #retryDuration put: 2000;
			at: #selector put: 'div';
			at: #mode put: #append;
			at: #useViewTransition put: true;
			at: #namespace put: #svg;
			yourself) ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'id: event1'
		'retry: 2000'
		'data: selector div'
		'data: mode append'
		'data: useViewTransition true'
		'data: namespace svg'
		'data: elements <div>Merge</div>').
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchElementsDefaults
	| actual expected |
	actual := Datastar streamContents: [ :ds |
		ds patchElements: '<div>Merge</div>' ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: elements <div>Merge</div>').
	self assert: actual = expected.

	actual := Datastar streamContents: [ :ds |
		ds patchElements: '<div>Merge</div>' options: (Dictionary new
			at: #mode put: #outer;
			at: #useViewTransition put: false;
			at: #namespace put: #html;
			at: #retryDuration put: 1000;
			yourself) ].
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchElementsMultilineLfCrCrlfAndBlankLines
	| expectedMultiline htmlLf htmlCr htmlCrlf expectedBlank |
	expectedMultiline := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: elements <div>'
		'data: elements   <span>Merge</span>'
		'data: elements </div>').
	htmlLf := '<div>' , self lf , '  <span>Merge</span>' , self lf , '</div>'.
	htmlCr := '<div>' , self cr , '  <span>Merge</span>' , self cr , '</div>'.
	htmlCrlf := '<div>' , self crlf , '  <span>Merge</span>' , self crlf , '</div>'.
	self assert: (Datastar streamContents: [ :ds | ds patchElements: htmlLf ]) = expectedMultiline.
	self assert: (Datastar streamContents: [ :ds | ds patchElements: htmlCr ]) = expectedMultiline.
	self assert: (Datastar streamContents: [ :ds | ds patchElements: htmlCrlf ]) = expectedMultiline.
	self assert: (Datastar streamContents: [ :ds | ds patchElements: htmlCrlf , self crlf ]) = expectedMultiline.

	expectedBlank := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: elements <a>'
		'data: elements '
		'data: elements </a>').
	self assert: (Datastar streamContents: [ :ds |
		ds patchElements: '<a>' , self lf , self lf , '</a>' ]) = expectedBlank.
	self assert: (Datastar streamContents: [ :ds |
		ds patchElements: '<a>' , self cr , self crlf , '</a>' ]) = expectedBlank! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchElementsTwoEventsAndCascading
	| out ds returned actual expected |
	out := WriteStream on: String new.
	ds := Datastar on: out.
	returned := ds patchElements: '<div>Merge</div>'.
	self assert: returned == ds.
	ds patchElements: '<div>Merge 2</div>'.
	actual := out contents.
	expected := (self sseFrame: #(
		'event: datastar-patch-elements'
		'data: elements <div>Merge</div>'))
		, (self sseFrame: #(
			'event: datastar-patch-elements'
			'data: elements <div>Merge 2</div>')).
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchElementsUnicode
	| html actual expected |
	html := '<div>caf'
		, (self unicodeStringWithCodePoint: 16rE9)
		, ' '
		, (self unicodeStringWithCodePoint: 16r20AC)
		, '</div>'.
	actual := Datastar streamContents: [ :ds | ds patchElements: html ].
	expected := 'event: datastar-patch-elements' , self lf
		, 'data: elements ' , html , self lf
		, self lf.
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchElementsViewTransitionSelector
	| actual expected |
	actual := Datastar streamContents: [ :ds |
		ds patchElements: '<div id="feed"><span>1</span></div>' options: (Dictionary new
			at: #selector put: '#feed';
			at: #mode put: #inner;
			at: #useViewTransition put: true;
			at: #viewTransitionSelector put: '#main';
			at: #namespace put: #svg;
			yourself) ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: selector #feed'
		'data: mode inner'
		'data: useViewTransition true'
		'data: viewTransitionSelector #main'
		'data: namespace svg'
		'data: elements <div id="feed"><span>1</span></div>').
	self assert: actual = expected.

	actual := Datastar streamContents: [ :ds |
		ds patchElements: '<div>Merge</div>' options: (Dictionary new
			at: #useViewTransition put: false;
			at: #viewTransitionSelector put: '#main';
			yourself) ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: elements <div>Merge</div>').
	self assert: actual = expected.

	actual := Datastar streamContents: [ :ds |
		ds patchElements: '<div>Merge</div>' options: (Dictionary new
			at: #viewTransitionSelector put: '#main';
			yourself) ].
	self assert: actual = expected.

	actual := Datastar streamContents: [ :ds |
		ds patchElements: '<div>Merge</div>' options: (Dictionary new
			at: #useViewTransition put: true;
			at: #viewTransitionSelector put: '';
			yourself) ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: useViewTransition true'
		'data: elements <div>Merge</div>').
	self assert: actual = expected.

	actual := Datastar streamContents: [ :ds |
		ds removeElements: '#target' options: (Dictionary new
			at: #useViewTransition put: true;
			at: #viewTransitionSelector put: '#main';
			yourself) ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: selector #target'
		'data: mode remove'
		'data: useViewTransition true'
		'data: viewTransitionSelector #main').
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchElementsZeroRetryDuration
	| actual expected |
	actual := Datastar streamContents: [ :ds |
		ds patchElements: '<div>ok</div>' options: (Dictionary new
			at: #retryDuration put: 0;
			yourself) ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'retry: 0'
		'data: elements <div>ok</div>').
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchSignalsAllOptions
	| actual expected |
	actual := Datastar streamContents: [ :ds |
		ds patchSignals: '{"one":1,"two":2}' options: (Dictionary new
			at: #eventId put: 'event1';
			at: #retryDuration put: 2000;
			at: #onlyIfMissing put: true;
			yourself) ].
	expected := self sseFrame: #(
		'event: datastar-patch-signals'
		'id: event1'
		'retry: 2000'
		'data: onlyIfMissing true'
		'data: signals {"one":1,"two":2}').
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchSignalsDefaults
	| actual expected |
	actual := Datastar streamContents: [ :ds |
		ds patchSignals: '{"one":1,"two":2}' ].
	expected := self sseFrame: #(
		'event: datastar-patch-signals'
		'data: signals {"one":1,"two":2}').
	self assert: actual = expected.

	actual := Datastar streamContents: [ :ds |
		ds patchSignals: '{"one":1,"two":2}' onlyIfMissing: false ].
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchSignalsMultilineJson
	| expected jsonLf jsonCrlf |
	expected := self sseFrame: #(
		'event: datastar-patch-signals'
		'data: signals {'
		'data: signals "one": "first signal",'
		'data: signals "two":  '
		'data: signals "second signal"}').
	jsonLf := '{' , self lf , '"one": "first signal",' , self lf , '"two":  ' , self lf , '"second signal"}'.
	jsonCrlf := '{' , self crlf , '"one": "first signal",' , self crlf , '"two":  ' , self crlf , '"second signal"}'.
	self assert: (Datastar streamContents: [ :ds | ds patchSignals: jsonLf ]) = expected.
	self assert: (Datastar streamContents: [ :ds | ds patchSignals: jsonCrlf ]) = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchSignalsRejectsInvalidInput
	| ds |
	ds := Datastar on: (WriteStream on: String new).
	self should: [ ds patchSignals: nil ] raise: Error.
	self should: [ ds patchSignals: '' ] raise: Error.
	self should: [ ds patchSignals: 123 ] raise: Error.
	self should: [ ds patchSignals: '{"a":1}' onlyIfMissing: 'true' ] raise: Error! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testPatchSignalsRemoveSignals
	| actual expected |
	actual := Datastar streamContents: [ :ds |
		ds patchSignals: '{"one":null,"two":{"alpha":null}}' options: (Dictionary new
			at: #eventId put: 'event1';
			at: #retryDuration put: 2000;
			yourself) ].
	expected := self sseFrame: #(
		'event: datastar-patch-signals'
		'id: event1'
		'retry: 2000'
		'data: signals {"one":null,"two":{"alpha":null}}').
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testReadSignalsGetDictionaryAndDelete
	| dict capturedMethod |
	dict := Dictionary new
		at: 'datastar' put: '{"count":42}';
		yourself.
	self assert: (Datastar
		readSignalsForMethod: 'GET'
		query: dict
		body: nil
		parser: [ :json | json ]) = '{"count":42}'.
	capturedMethod := Datastar
		readSignalsForMethod: 'delete'
		query: 'foo=1&datastar=%7B%22ok%22%3Atrue%7D'
		body: '{"ignored":true}'
		parser: [ :json | json ].
	self assert: capturedMethod = '{"ok":true}'! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testReadSignalsGetQueryStringAndUtf8
	| captured expectedUtf8 decoded |
	captured := Datastar
		readSignalsForMethod: 'GET'
		query: '?foo=bar&datastar=%7B%22msg%22%3A%22hello+world%21%22%2C%22pct%22%3A%22100%25%22%7D&baz=1'
		body: nil
		parser: [ :json | json ].
	self assert: captured = '{"msg":"hello world!!","pct":"100%"}'.

	expectedUtf8 := '{"name":"caf'
		, (self unicodeStringWithCodePoint: 16rE9)
		, ' '
		, (self unicodeStringWithCodePoint: 16r20AC)
		, ' '
		, (self unicodeStringWithCodePoint: 16r1F600)
		, '"}'.
	decoded := Datastar
		readSignalsForMethod: 'get'
		query: 'datastar=%7b%22name%22%3a%22caf%c3%a9%20%E2%82%AC%20%F0%9F%98%80%22%7d'
		body: nil
		parser: [ :json | json ].
	self assert: decoded = expectedUtf8! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testReadSignalsGlobalParserHookAndErrors
	| previous result |
	previous := Datastar jsonParser.
	[
		Datastar jsonParser: nil.
		self should: [
			Datastar readSignalsForMethod: 'GET' query: '' body: nil ] raise: Error.
		self should: [
			Datastar readSignalsForMethod: 'POST' query: nil body: '{}' parser: nil ] raise: Error.
		Datastar jsonParser: [ :json | 'parsed:' , json ].
		result := Datastar readSignalsForMethod: 'POST' query: nil body: '{"a":1}'.
		self assert: result = 'parsed:{"a":1}'.
		self should: [
			Datastar readSignalsForMethod: 'POST' query: nil body: '{bad' parser: [ :json |
				self error: 'invalid json' ] ] raise: Error
	] ensure: [ Datastar jsonParser: previous ]! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testReadSignalsInvalidPercentAndUtf8Errors
	| passthrough |
	passthrough := [ :json | json ].
	#(
		'datastar=%'
		'datastar=%2'
		'datastar=%ZZ'
		'datastar=%80'
		'datastar=%C3'
		'datastar=%C3%20'
		'datastar=%E0%80%AF'
		'datastar=%ED%A0%80'
		'datastar=%F4%90%80%80'
		'datastar=%C0%AF'
	) do: [ :badQuery |
		self should: [
			Datastar readSignalsForMethod: 'GET' query: badQuery body: nil parser: passthrough ] raise: Error ]! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testReadSignalsMissingOrEmptyReturnsEmptyDictionary
	| passthrough result |
	passthrough := [ :json | self error: 'parser should not run on empty input' ].
	result := Datastar readSignalsForMethod: 'GET' query: nil body: nil parser: passthrough.
	self assert: result isEmpty.
	result := Datastar readSignalsForMethod: 'GET' query: 'foo=1&bar=2' body: nil parser: passthrough.
	self assert: result isEmpty.
	result := Datastar readSignalsForMethod: 'GET' query: 'datastar=' body: nil parser: passthrough.
	self assert: result isEmpty.
	result := Datastar readSignalsForMethod: 'POST' query: nil body: nil parser: passthrough.
	self assert: result isEmpty.
	result := Datastar readSignalsForMethod: 'POST' query: nil body: '' parser: passthrough.
	self assert: result isEmpty! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testReadSignalsPostPutPatchBody
	#('POST' 'PUT' 'PATCH') do: [ :method |
		| actual |
		actual := Datastar
			readSignalsForMethod: method
			query: 'datastar=%7B%22ignored%22%3A1%7D'
			body: '{"one":1}'
			parser: [ :json | json ].
		self assert: actual = '{"one":1}' ]! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testRejectsNewlineInjectionInFields
	| ds |
	ds := Datastar on: (WriteStream on: String new).
	(Array with: self lf with: self cr) do: [ :eol |
		self should: [
			ds sendEvent: 'datastar-patch-elements' , eol , 'id: forged' dataLines: #('elements <div/>') eventId: nil retryDuration: nil ] raise: Error.
		self should: [
			ds patchElements: '<div/>' options: (Dictionary new at: #eventId put: '1' , eol , 'retry: 1'; yourself) ] raise: Error.
		self should: [
			ds patchElements: '<div/>' options: (Dictionary new at: #selector put: '#a' , eol , 'data: mode remove'; yourself) ] raise: Error.
		self should: [
			ds patchElements: '<div/>' options: (Dictionary new at: #useViewTransition put: true; at: #viewTransitionSelector put: '#main' , eol , 'data: mode remove'; yourself) ] raise: Error.
		self should: [
			ds patchElements: '<div/>' mode: 'outer' , eol , 'injected' ] raise: Error.
		self should: [
			ds patchElements: '<div/>' mode: #outer selector: '#a' namespace: 'html' , eol , 'injected' ] raise: Error.
		self should: [
			ds sendEvent: 'datastar-patch-elements' dataLines: (Array with: 'elements <div/>' , eol , 'data: forged') eventId: nil retryDuration: nil ] raise: Error.
		self should: [
			ds executeScript: 'x()' options: (Dictionary new at: #attributes put: (Array with: 'type="text/javascript"' , eol); yourself) ] raise: Error.
		self should: [
			ds executeScript: 'x()' options: (Dictionary new at: #attributes put: (Dictionary new at: 'data-a' put: 'ok' , eol; yourself); yourself) ] raise: Error ]! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testRemoveElementsAllOptions
	| actual expected |
	actual := Datastar streamContents: [ :ds |
		ds removeElements: '#target' options: (Dictionary new
			at: #eventId put: 'event1';
			at: #retryDuration put: 2000;
			at: #useViewTransition put: true;
			yourself) ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'id: event1'
		'retry: 2000'
		'data: selector #target'
		'data: mode remove'
		'data: useViewTransition true').
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testRemoveElementsDefaults
	| actual expected |
	actual := Datastar streamContents: [ :ds |
		ds removeElements: '#target' ].
	expected := self sseFrame: #(
		'event: datastar-patch-elements'
		'data: selector #target'
		'data: mode remove').
	self assert: actual = expected! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testRemoveElementsRequiresSelector
	| ds |
	ds := Datastar on: (WriteStream on: String new).
	self should: [ ds removeElements: nil ] raise: Error.
	self should: [ ds removeElements: '' ] raise: Error.
	self should: [ ds removeElements: 123 ] raise: Error! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testSseHeadersAndStreamContents
	| headers http11 |
	headers := Datastar sseHeaders.
	self assert: (headers at: 'Cache-Control') = 'no-cache'.
	self assert: (headers at: 'Content-Type') = 'text/event-stream'.
	self assert: (headers includesKey: 'Connection') not.

	http11 := Datastar sseHeadersForHttp11.
	self assert: (http11 at: 'Cache-Control') = 'no-cache'.
	self assert: (http11 at: 'Content-Type') = 'text/event-stream'.
	self assert: (http11 at: 'Connection') = 'keep-alive'! !

!DatastarTest methodsFor: 'tests' stamp: 'DS 1/1/2026 00:00'!
testValidationErrors
	| ds |
	ds := Datastar on: (WriteStream on: String new).
	self should: [ ds patchElements: '<div/>' mode: #bogus ] raise: Error.
	self should: [ ds patchElements: '<div/>' mode: '' ] raise: Error.
	self should: [ ds patchElements: '<div/>' mode: #outer selector: '#a' namespace: #xml ] raise: Error.
	self should: [ ds patchElements: '<div/>' options: (Dictionary new at: #unknown put: 1; yourself) ] raise: Error.
	self should: [ ds removeElements: '#a' options: (Dictionary new at: #selector put: '#b'; yourself) ] raise: Error.
	self should: [ ds patchSignals: '{"a":1}' options: (Dictionary new at: #mode put: #outer; yourself) ] raise: Error.
	self should: [ ds executeScript: 'x()' options: (Dictionary new at: #selector put: 'body'; yourself) ] raise: Error.
	self should: [ ds patchElements: '<div/>' options: (Dictionary new at: #retryDuration put: -1; yourself) ] raise: Error.
	self should: [ ds patchElements: '<div/>' options: (Dictionary new at: #retryDuration put: '2000'; yourself) ] raise: Error.
	self should: [ ds patchElements: '<div/>' options: (Dictionary new at: #useViewTransition put: 'true'; yourself) ] raise: Error.
	self should: [ ds patchElements: '<div/>' options: (Dictionary new at: #useViewTransition put: true; at: #viewTransitionSelector put: 123; yourself) ] raise: Error.
	self should: [ ds executeScript: 'x()' options: (Dictionary new at: #autoRemove put: 1; yourself) ] raise: Error.
	self should: [ ds executeScript: 'x()' options: (Dictionary new at: #attributes put: 'type="module"'; yourself) ] raise: Error.
	self should: [ ds executeScript: 'x()' options: (Dictionary new at: #attributes put: (Dictionary new at: 'bad name' put: '1'; yourself); yourself) ] raise: Error.
	self should: [ ds executeScript: nil ] raise: Error.
	self should: [ ds patchElements: 123 ] raise: Error.
	self should: [ ds patchElements: '<div/>' options: 'bad' ] raise: Error.
	self should: [ ds sendEvent: '' dataLines: #() eventId: nil retryDuration: nil ] raise: Error.
	self should: [ ds sendEvent: 'ev' dataLines: #() eventId: 123 retryDuration: nil ] raise: Error.
	self should: [ Datastar readSignalsForMethod: 123 query: '' body: nil parser: [ :j | j ] ] raise: Error.
	self should: [ Datastar readSignalsForMethod: 'POST' query: nil body: 123 parser: [ :j | j ] ] raise: Error! !
