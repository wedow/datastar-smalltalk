"
Streaming Zinc HTTP entity for text/event-stream responses driven by a
one-argument block receiving a Datastar encoder.
"
Class {
	#name : 'DatastarZnStreamingEntity',
	#superclass : 'ZnEntity',
	#instVars : [
		'streamBlock'
	],
	#category : 'Datastar-Zinc',
	#package : 'Datastar-Zinc'
}

{ #category : 'testing' }
DatastarZnStreamingEntity class >> designatedMimeType [
	^ nil
]

{ #category : 'testing' }
DatastarZnStreamingEntity class >> matches: mimeType [
	^ false
]

{ #category : 'instance creation' }
DatastarZnStreamingEntity class >> onBlock: aBlock [
	^ (self type: (ZnMimeType main: 'text' sub: 'event-stream'))
		streamBlock: aBlock;
		yourself
]

{ #category : 'testing' }
DatastarZnStreamingEntity >> isEmpty [
	^ false
]

{ #category : 'initialize-release' }
DatastarZnStreamingEntity >> readFrom: aStream [
	self shouldNotImplement
]

{ #category : 'accessing' }
DatastarZnStreamingEntity >> streamBlock [
	^ streamBlock
]

{ #category : 'accessing' }
DatastarZnStreamingEntity >> streamBlock: aBlock [
	streamBlock := aBlock
]

{ #category : 'writing' }
DatastarZnStreamingEntity >> writeOn: outputStream [
	| sseStream sse |
	outputStream flush.
	sseStream := DatastarZnStream on: outputStream.
	sse := Datastar on: sseStream.
	streamBlock value: sse
]
