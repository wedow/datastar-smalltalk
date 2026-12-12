"
SUnit tests for the Pharo Zinc Datastar SSE and ReadSignals adapter.
"
Class {
	#name : 'DatastarZincTest',
	#superclass : 'TestCase',
	#category : 'Datastar-Zinc-Tests',
	#package : 'Datastar-Zinc-Tests'
}

{ #category : 'private' }
DatastarZincTest >> lf [
	^ String with: Character lf
]

{ #category : 'tests' }
DatastarZincTest >> testConcreteSubclassLookupUnaffected [
	| entity |
	entity := ZnEntity readFrom: 'hello' asByteArray readStream usingType: ZnMimeType textPlain andLength: 5.
	self assert: entity contents equals: 'hello'
]

{ #category : 'tests' }
DatastarZincTest >> testLiveHttpStreamingWithZnServer [
	ZnServer withOSAssignedPortDo: [ :server |
		| client body expected |
		server delegate: (ZnDefaultServerDelegate empty
			map: 'sse' to: [ :request |
				DatastarZinc sseResponseFor: request do: [ :sse |
					sse
						patchElements: '<div id="status">ok</div>';
						patchSignals: '{"done":true}' ] ];
			yourself).
		client := ZnClient new
			url: server localUrl / 'sse';
			yourself.
		[
			body := client get.
			self assert: client isSuccess.
			self assert: client response contentType equals: (ZnMimeType main: 'text' sub: 'event-stream').
			self assert: (client response headers at: 'Cache-Control') equals: 'no-cache'.
			expected := 'event: datastar-patch-elements' , self lf
				, 'data: elements <div id="status">ok</div>' , self lf , self lf
				, 'event: datastar-patch-signals' , self lf
				, 'data: signals {"done":true}' , self lf , self lf.
			self assert: body equals: expected
		] ensure: [ client close ] ]
]

{ #category : 'tests' }
DatastarZincTest >> testReadSignalsDeleteQuery [
	| request signals |
	request := ZnRequest delete: '/items?datastar=%7B%22id%22%3A7%7D'.
	signals := DatastarZinc readSignalsFrom: request.
	self assert: (signals at: 'id') equals: 7
]

{ #category : 'tests' }
DatastarZincTest >> testReadSignalsGetQueryUtf8 [
	| request signals |
	request := ZnRequest get: '/events?datastar=%7B%22city%22%3A%22caf%C3%A9%22%2C%22n%22%3A3%7D'.
	signals := DatastarZinc readSignalsFrom: request.
	self assert: (signals at: 'city') equals: 'caf' , (String with: (Character codePoint: 16rE9)).
	self assert: (signals at: 'n') equals: 3
]

{ #category : 'tests' }
DatastarZincTest >> testReadSignalsInvalidJsonRaisesError [
	| request |
	request := ZnRequest post: '/action'.
	request entity: (ZnEntity json: '{bad').
	self should: [ DatastarZinc readSignalsFrom: request ] raise: Error
]

{ #category : 'tests' }
DatastarZincTest >> testReadSignalsPostBodyAndCustomParser [
	| request signals |
	request := ZnRequest post: '/action'.
	request entity: (ZnEntity json: '{"count":9,"active":true}').
	signals := DatastarZinc readSignalsFrom: request.
	self assert: (signals at: 'count') equals: 9.
	self assert: (signals at: 'active') equals: true.

	signals := DatastarZinc
		readSignalsFrom: request
		parser: [ :json | 'custom:' , json ].
	self assert: signals equals: 'custom:{"count":9,"active":true}'
]

{ #category : 'tests' }
DatastarZincTest >> testReadSignalsPostEmptyBody [
	| request signals |
	request := ZnRequest post: '/action'.
	signals := DatastarZinc readSignalsFrom: request.
	self assert: signals isEmpty
]

{ #category : 'tests' }
DatastarZincTest >> testSdkConformanceEndpointGetAndPost [
	ZnServer withOSAssignedPortDo: [ :server |
		| client getPayload postPayload getBody postBody expectedGet expectedPost |
		server delegate: DatastarZincSdkTestServer delegate.
		getPayload := '{"events":[',
			'{"type":"patchElements","elements":"<div id=\"a\">1</div>","selector":"#a","mode":"inner","useViewTransition":true,"viewTransitionSelector":"#main","eventId":"e1","retryDuration":2000},',
			'{"type":"patchSignals","signals":{"one":1,"two":2},"onlyIfMissing":true},',
			'{"type":"patchSignals","signals-raw":"{\n\"raw\": true\n}"},',
			'{"type":"executeScript","script":"go()","autoRemove":false,"attributes":{"type":"text/javascript"}}',
			']}'.
		postPayload := '{"events":[{"type":"patchElements","elements":"<div>Merge</div>"}]}'.
		client := ZnClient new.
		[
			getBody := client
				url: ((server localUrl / 'test') queryAt: 'datastar' put: getPayload; yourself);
				get.
			self assert: client isSuccess.
			expectedGet := 'event: datastar-patch-elements' , self lf
				, 'id: e1' , self lf
				, 'retry: 2000' , self lf
				, 'data: selector #a' , self lf
				, 'data: mode inner' , self lf
				, 'data: useViewTransition true' , self lf
				, 'data: viewTransitionSelector #main' , self lf
				, 'data: elements <div id="a">1</div>' , self lf , self lf
				, 'event: datastar-patch-signals' , self lf
				, 'data: onlyIfMissing true' , self lf
				, 'data: signals {"one":1,"two":2}' , self lf , self lf
				, 'event: datastar-patch-signals' , self lf
				, 'data: signals {' , self lf
				, 'data: signals "raw": true' , self lf
				, 'data: signals }' , self lf , self lf
				, 'event: datastar-patch-elements' , self lf
				, 'data: selector body' , self lf
				, 'data: mode append' , self lf
				, 'data: elements <script type="text/javascript">go()</script>' , self lf , self lf.
			self assert: getBody equals: expectedGet.

			postBody := client
				url: server localUrl / 'test';
				entity: (ZnEntity json: postPayload);
				post.
			self assert: client isSuccess.
			expectedPost := 'event: datastar-patch-elements' , self lf
				, 'data: elements <div>Merge</div>' , self lf , self lf.
			self assert: postBody equals: expectedPost
		] ensure: [ client close ] ]
]

{ #category : 'tests' }
DatastarZincTest >> testSseResponseHeadersAndUtf8BinarySerialization [
	| request response rawOut decoded expected |
	request := ZnRequest get: '/sse'.
	response := DatastarZinc sseResponseFor: request do: [ :sse |
		sse patchElements: '<div>caf' , (String with: (Character codePoint: 16rE9)) , '</div>' ].
	self assert: response status equals: 200.
	self assert: response contentType equals: (ZnMimeType main: 'text' sub: 'event-stream').
	self assert: (response headers at: 'Cache-Control') equals: 'no-cache'.
	self assert: (response headers at: 'Transfer-Encoding') equals: 'chunked'.
	self assert: (response headers at: 'Connection') equals: 'keep-alive'.

	rawOut := ByteArray new writeStream.
	response entity writeOn: rawOut.
	decoded := rawOut contents utf8Decoded.
	expected := 'event: datastar-patch-elements' , self lf
		, 'data: elements <div>caf' , (String with: (Character codePoint: 16rE9)) , '</div>' , self lf
		, self lf.
	self assert: decoded equals: expected
]

{ #category : 'tests' }
DatastarZincTest >> testSseResponseHttp10OmitsKeepAlive [
	| request response |
	request := ZnRequest get: '/sse'.
	request requestLine version: 'HTTP/1.0'.
	response := DatastarZinc sseResponseFor: request do: [ :sse | ].
	self deny: (response headers includesKey: 'Connection')
]
