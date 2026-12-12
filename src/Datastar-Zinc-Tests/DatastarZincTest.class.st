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
