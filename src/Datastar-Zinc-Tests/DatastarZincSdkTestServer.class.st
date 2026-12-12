"
Pharo Zinc HTTP server implementing Datastar's official /test endpoint for the
datastar-sdk-tests Go conformance suite.
"
Class {
	#name : 'DatastarZincSdkTestServer',
	#superclass : 'Object',
	#category : 'Datastar-Zinc-Tests',
	#package : 'Datastar-Zinc-Tests'
}

{ #category : 'delegates' }
DatastarZincSdkTestServer class >> delegate [
	^ ZnDefaultServerDelegate empty
		map: 'test' to: [ :request | self handleTestRequest: request ];
		yourself
]

{ #category : 'events' }
DatastarZincSdkTestServer class >> emitEvent: event on: sse [
	| eventType |
	eventType := event at: 'type'.
	eventType = 'patchElements' ifTrue: [
		^ self emitPatchElements: event on: sse ].
	eventType = 'patchSignals' ifTrue: [
		^ self emitPatchSignals: event on: sse ].
	eventType = 'executeScript' ifTrue: [
		^ self emitExecuteScript: event on: sse ].
	self error: 'Unknown Datastar conformance event type: ' , eventType asString
]

{ #category : 'events' }
DatastarZincSdkTestServer class >> emitExecuteScript: event on: sse [
	| options |
	options := self
		optionsFrom: event
		keys: #('autoRemove' 'attributes' 'eventId' 'retryDuration').
	sse executeScript: (event at: 'script') options: options
]

{ #category : 'events' }
DatastarZincSdkTestServer class >> emitPatchElements: event on: sse [
	| options |
	options := self
		optionsFrom: event
		keys: #('selector' 'mode' 'useViewTransition' 'viewTransitionSelector' 'namespace' 'eventId' 'retryDuration').
	sse
		patchElements: (event at: 'elements' ifAbsent: [ nil ])
		options: options
]

{ #category : 'events' }
DatastarZincSdkTestServer class >> emitPatchSignals: event on: sse [
	| rawSignals signalsJson options |
	rawSignals := event at: 'signals-raw' ifAbsent: [ nil ].
	signalsJson := rawSignals notNil
		ifTrue: [ rawSignals ]
		ifFalse: [ STONJSON toString: (event at: 'signals') ].
	options := self
		optionsFrom: event
		keys: #('onlyIfMissing' 'eventId' 'retryDuration').
	sse patchSignals: signalsJson options: options
]

{ #category : 'handling' }
DatastarZincSdkTestServer class >> handleTestRequest: aZnRequest [
	| payload events |
	payload := DatastarZinc
		readSignalsFrom: aZnRequest
		parser: [ :json | self parseJsonOrdered: json ].
	events := payload at: 'events' ifAbsent: [ #() ].
	^ DatastarZinc sseResponseFor: aZnRequest do: [ :sse |
		events do: [ :event | self emitEvent: event on: sse ] ]
]

{ #category : 'private' }
DatastarZincSdkTestServer class >> optionsFrom: event keys: keyNames [
	| options |
	options := Dictionary new.
	keyNames do: [ :key |
		(event includesKey: key) ifTrue: [
			| value |
			value := event at: key.
			value notNil ifTrue: [
				options at: key asSymbol put: value ] ] ].
	^ options
]

{ #category : 'json' }
DatastarZincSdkTestServer class >> parseJsonOrdered: aString [
	| stream reader value |
	stream := aString readStream.
	reader := STONReader on: stream.
	reader consumeWhitespace.
	value := self readJsonValueFrom: stream reader: reader.
	stream atEnd ifFalse: [ self error: 'Unexpected trailing JSON input' ].
	^ value
]

{ #category : 'json' }
DatastarZincSdkTestServer class >> readJsonArrayFrom: stream reader: reader [
	| items |
	reader expectChar: $[.
	items := OrderedCollection new.
	(reader matchChar: $]) ifTrue: [ ^ items asArray ].
	[ stream atEnd ] whileFalse: [
		items add: (self readJsonValueFrom: stream reader: reader).
		(reader matchChar: $]) ifTrue: [ ^ items asArray ].
		reader expectChar: $, ].
	self error: 'Expected ] in JSON array'
]

{ #category : 'json' }
DatastarZincSdkTestServer class >> readJsonObjectFrom: stream reader: reader [
	| dict key value |
	reader expectChar: ${.
	dict := OrderedDictionary new.
	(reader matchChar: $}) ifTrue: [ ^ dict ].
	[ stream atEnd ] whileFalse: [
		stream peek = $" ifFalse: [ self error: 'Expected JSON string key' ].
		key := reader parseString.
		reader expectChar: $:.
		value := self readJsonValueFrom: stream reader: reader.
		dict at: key put: value.
		(reader matchChar: $}) ifTrue: [ ^ dict ].
		reader expectChar: $, ].
	self error: 'Expected } in JSON object'
]

{ #category : 'json' }
DatastarZincSdkTestServer class >> readJsonValueFrom: stream reader: reader [
	| ch |
	reader consumeWhitespace.
	stream atEnd ifTrue: [ self error: 'Unexpected end of JSON input' ].
	ch := stream peek.
	ch = ${ ifTrue: [ ^ self readJsonObjectFrom: stream reader: reader ].
	ch = $[ ifTrue: [ ^ self readJsonArrayFrom: stream reader: reader ].
	^ reader parseSimpleValue
]

{ #category : 'server' }
DatastarZincSdkTestServer class >> startOn: portNumber [
	| server |
	server := ZnServer on: portNumber.
	server delegate: self delegate.
	server start.
	^ server
]
