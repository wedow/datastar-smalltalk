"
Pharo Zinc HTTP adapter for Datastar v1 SSE responses and request signal
extraction.
"
Class {
	#name : 'DatastarZinc',
	#superclass : 'Object',
	#category : 'Datastar-Zinc',
	#package : 'Datastar-Zinc'
}

{ #category : 'signals' }
DatastarZinc class >> readSignalsFrom: aZnRequest [
	^ self
		readSignalsFrom: aZnRequest
		parser: [ :json | STONJSON fromString: json ]
]

{ #category : 'signals' }
DatastarZinc class >> readSignalsFrom: aZnRequest parser: aParserBlock [
	| method raw |
	aParserBlock isNil ifTrue: [
		^ self error: 'No Datastar JSON parser configured' ].
	method := aZnRequest method asString asUppercase.
	(method = 'GET' or: [ method = 'DELETE' ])
		ifTrue: [
			raw := aZnRequest uri
				queryAt: Datastar datastarKey
				ifAbsent: [ nil ] ]
		ifFalse: [
			raw := aZnRequest hasEntity
				ifTrue: [ aZnRequest contents ]
				ifFalse: [ nil ].
			(raw isKindOf: ByteArray) ifTrue: [ raw := raw utf8Decoded ] ].
	^ Datastar readSignalsFromJson: raw parser: aParserBlock
]

{ #category : 'responses' }
DatastarZinc class >> sseResponseDo: aBlock [
	^ self sseResponseFor: nil do: aBlock
]

{ #category : 'responses' }
DatastarZinc class >> sseResponseFor: aZnRequest do: aBlock [
	| response |
	response := ZnResponse ok: (DatastarZnStreamingEntity onBlock: aBlock).
	response headers at: 'Cache-Control' put: 'no-cache'.
	response setTransferEncodingChunked.
	(aZnRequest isNil or: [ aZnRequest requestLine version = 'HTTP/1.1' ]) ifTrue: [
		response headers at: 'Connection' put: 'keep-alive' ].
	^ response
]
