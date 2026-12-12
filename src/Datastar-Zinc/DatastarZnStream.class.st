"
Thread-safe UTF-8 stream wrapper over a binary HTTP output stream that flushes
after each Datastar SSE frame.
"
Class {
	#name : 'DatastarZnStream',
	#superclass : 'Object',
	#instVars : [
		'stream',
		'lock'
	],
	#category : 'Datastar-Zinc',
	#package : 'Datastar-Zinc'
}

{ #category : 'instance creation' }
DatastarZnStream class >> on: binaryOutputStream [
	^ self basicNew initializeOn:
		(ZnCharacterWriteStream on: binaryOutputStream encoding: 'utf8')
]

{ #category : 'accessing' }
DatastarZnStream >> flush [
	lock critical: [ stream flush ]
]

{ #category : 'initialize-release' }
DatastarZnStream >> initializeOn: aCharacterStream [
	stream := aCharacterStream.
	lock := Mutex new.
	^ self
]

{ #category : 'accessing' }
DatastarZnStream >> nextPut: aCharacter [
	lock critical: [ stream nextPut: aCharacter ].
	^ aCharacter
]

{ #category : 'accessing' }
DatastarZnStream >> nextPutAll: aString [
	lock critical: [
		stream
			nextPutAll: aString;
			flush ].
	^ aString
]
