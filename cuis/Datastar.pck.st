'From Cuis7.9 [latest update: #8149] on 1 January 2026 at 12:00:00 am'!
'Description Datastar v1 Server-Sent Events (SSE) encoder and signal reader written in pure ANSI Smalltalk. Transport-agnostic: writes UTF-8-ready text frames onto any puttable stream and delegates HTTP/UTF-8 encoding and flushing to adapters.'!
!provides: 'Datastar' 1 0!
SystemOrganization addCategory: #Datastar!

!classDefinition: #Datastar category: #Datastar!
Object subclass: #Datastar
	instanceVariableNames: 'stream'
	classVariableNames: 'JsonParser'
	poolDictionaries: ''
	category: 'Datastar'!
!classDefinition: 'Datastar class' category: #Datastar!
Datastar class
	instanceVariableNames: ''!

!Datastar commentStamp: 'DS 1/1/2026 00:00' prior: 0!
Datastar v1 Server-Sent Events (SSE) encoder and signal reader written in pure
ANSI Smalltalk. Transport-agnostic: writes UTF-8-ready text frames onto any
puttable stream and delegates HTTP/UTF-8 encoding and flushing to adapters.!

!Datastar class methodsFor: 'constants' stamp: 'DS 1/1/2026 00:00'!
datastarKey
	^ 'datastar'! !

!Datastar class methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
decodeUtf8Byte: byte from: aReadStream to: outStream
	| b2 b3 b4 cp |
	byte < 16r80 ifTrue: [
		outStream nextPut: (Character codePoint: byte).
		^ self ].
	(byte between: 16rC2 and: 16rDF) ifTrue: [
		b2 := self nextUtf8ContinuationByteFrom: aReadStream.
		cp := ((byte bitAnd: 16r1F) bitShift: 6) bitOr: (b2 bitAnd: 16r3F).
		outStream nextPut: (Character codePoint: cp).
		^ self ].
	(byte between: 16rE0 and: 16rEF) ifTrue: [
		b2 := self nextUtf8ContinuationByteFrom: aReadStream.
		b3 := self nextUtf8ContinuationByteFrom: aReadStream.
		cp := (((byte bitAnd: 16r0F) bitShift: 12) bitOr: ((b2 bitAnd: 16r3F) bitShift: 6)) bitOr: (b3 bitAnd: 16r3F).
		(cp < 16r800 or: [ cp between: 16rD800 and: 16rDFFF ]) ifTrue: [
			^ self error: 'Invalid UTF-8 sequence in Datastar query' ].
		outStream nextPut: (Character codePoint: cp).
		^ self ].
	(byte between: 16rF0 and: 16rF4) ifTrue: [
		b2 := self nextUtf8ContinuationByteFrom: aReadStream.
		b3 := self nextUtf8ContinuationByteFrom: aReadStream.
		b4 := self nextUtf8ContinuationByteFrom: aReadStream.
		cp := ((((byte bitAnd: 16r07) bitShift: 18) bitOr: ((b2 bitAnd: 16r3F) bitShift: 12)) bitOr: ((b3 bitAnd: 16r3F) bitShift: 6)) bitOr: (b4 bitAnd: 16r3F).
		(cp < 16r10000 or: [ cp > 16r10FFFF ]) ifTrue: [
			^ self error: 'Invalid UTF-8 sequence in Datastar query' ].
		outStream nextPut: (Character codePoint: cp).
		^ self ].
	^ self error: 'Invalid UTF-8 sequence in Datastar query'! !

!Datastar class methodsFor: 'constants' stamp: 'DS 1/1/2026 00:00'!
defaultNamespace
	^ #html! !

!Datastar class methodsFor: 'constants' stamp: 'DS 1/1/2026 00:00'!
defaultPatchMode
	^ #outer! !

!Datastar class methodsFor: 'constants' stamp: 'DS 1/1/2026 00:00'!
defaultRetryDuration
	^ 1000! !

!Datastar class methodsFor: 'signals' stamp: 'DS 1/1/2026 00:00'!
extractSignalsJsonForMethod: methodString query: queryStringOrDict body: bodyString
	| method |
	(methodString notNil and: [ methodString isString ]) ifFalse: [
		^ self error: 'Datastar HTTP method must be a String' ].
	method := methodString asString asUppercase.
	(method = 'GET' or: [ method = 'DELETE' ]) ifTrue: [
		queryStringOrDict isNil ifTrue: [ ^ nil ].
		queryStringOrDict isString ifTrue: [
			^ self queryParameterNamed: self datastarKey from: queryStringOrDict ].
		^ queryStringOrDict at: self datastarKey ifAbsent: [ nil ] ].
	bodyString isNil ifTrue: [ ^ nil ].
	bodyString isString ifFalse: [
		^ self error: 'Datastar request body must be a String' ].
	bodyString isEmpty ifTrue: [ ^ nil ].
	^ bodyString! !

!Datastar class methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
hexValueOf: aCharacter
	| code |
	code := aCharacter codePoint.
	(code between: 48 and: 57) ifTrue: [ ^ code - 48 ].
	(code between: 65 and: 70) ifTrue: [ ^ code - 55 ].
	(code between: 97 and: 102) ifTrue: [ ^ code - 87 ].
	^ self error: 'Invalid percent-encoding hex digit'! !

!Datastar class methodsFor: 'signals' stamp: 'DS 1/1/2026 00:00'!
jsonParser
	^ JsonParser! !

!Datastar class methodsFor: 'signals' stamp: 'DS 1/1/2026 00:00'!
jsonParser: aBlockOrNil
	JsonParser := aBlockOrNil! !

!Datastar class methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
nextPercentByteFrom: aReadStream
	| high low |
	aReadStream atEnd ifTrue: [ ^ self error: 'Truncated percent-encoding in Datastar query' ].
	high := self hexValueOf: aReadStream next.
	aReadStream atEnd ifTrue: [ ^ self error: 'Truncated percent-encoding in Datastar query' ].
	low := self hexValueOf: aReadStream next.
	^ (high bitShift: 4) + low! !

!Datastar class methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
nextUtf8ContinuationByteFrom: aReadStream
	| byte |
	(aReadStream atEnd not and: [ aReadStream next = $% ]) ifFalse: [
		^ self error: 'Incomplete UTF-8 percent-encoding in Datastar query' ].
	byte := self nextPercentByteFrom: aReadStream.
	(byte bitAnd: 16rC0) = 16r80 ifFalse: [
		^ self error: 'Invalid UTF-8 continuation byte in Datastar query' ].
	^ byte! !

!Datastar class methodsFor: 'instance creation' stamp: 'DS 1/1/2026 00:00'!
on: aStream
	^ self basicNew initializeOn: aStream! !

!Datastar class methodsFor: 'constants' stamp: 'DS 1/1/2026 00:00'!
patchElementsEventType
	^ 'datastar-patch-elements'! !

!Datastar class methodsFor: 'constants' stamp: 'DS 1/1/2026 00:00'!
patchSignalsEventType
	^ 'datastar-patch-signals'! !

!Datastar class methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
percentDecode: aString
	| in out ch byte |
	in := ReadStream on: aString.
	out := WriteStream on: String new.
	[ in atEnd ] whileFalse: [
		ch := in next.
		ch = $+
			ifTrue: [ out nextPut: Character space ]
			ifFalse: [
				ch = $%
					ifTrue: [
						byte := self nextPercentByteFrom: in.
						self decodeUtf8Byte: byte from: in to: out ]
					ifFalse: [ out nextPut: ch ] ] ].
	^ out contents! !

!Datastar class methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
queryParameterNamed: aKey from: queryString
	| len start amp eq segment rawKey rawValue |
	len := queryString size.
	len = 0 ifTrue: [ ^ nil ].
	start := (queryString at: 1) = $? ifTrue: [ 2 ] ifFalse: [ 1 ].
	[ start <= len ] whileTrue: [
		amp := start.
		[ amp <= len and: [ (queryString at: amp) ~= $& ] ] whileTrue: [ amp := amp + 1 ].
		amp > start ifTrue: [
			segment := queryString copyFrom: start to: amp - 1.
			eq := segment indexOf: $= ifAbsent: [ 0 ].
			eq = 0
				ifTrue: [
					rawKey := segment.
					rawValue := '' ]
				ifFalse: [
					rawKey := segment copyFrom: 1 to: eq - 1.
					rawValue := eq = segment size
						ifTrue: [ '' ]
						ifFalse: [ segment copyFrom: eq + 1 to: segment size ] ].
			(self percentDecode: rawKey) = aKey ifTrue: [
				^ self percentDecode: rawValue ] ].
		start := amp + 1 ].
	^ nil! !

!Datastar class methodsFor: 'signals' stamp: 'DS 1/1/2026 00:00'!
readSignalsForMethod: methodString query: queryStringOrDict body: bodyString
	^ self
		readSignalsForMethod: methodString
		query: queryStringOrDict
		body: bodyString
		parser: self jsonParser! !

!Datastar class methodsFor: 'signals' stamp: 'DS 1/1/2026 00:00'!
readSignalsForMethod: methodString query: queryStringOrDict body: bodyString parser: aParserBlock
	| json |
	aParserBlock isNil ifTrue: [ ^ self error: 'No Datastar JSON parser configured' ].
	json := self extractSignalsJsonForMethod: methodString query: queryStringOrDict body: bodyString.
	^ self readSignalsFromJson: json parser: aParserBlock! !

!Datastar class methodsFor: 'signals' stamp: 'DS 1/1/2026 00:00'!
readSignalsFromJson: jsonString parser: aParserBlock
	aParserBlock isNil ifTrue: [ ^ self error: 'No Datastar JSON parser configured' ].
	jsonString isNil ifTrue: [ ^ Dictionary new ].
	jsonString isString ifFalse: [
		^ self error: 'Datastar signals JSON must be a String' ].
	jsonString isEmpty ifTrue: [ ^ Dictionary new ].
	^ aParserBlock value: jsonString! !

!Datastar class methodsFor: 'constants' stamp: 'DS 1/1/2026 00:00'!
sseHeaders
	^ Dictionary new
		at: 'Cache-Control' put: 'no-cache';
		at: 'Content-Type' put: 'text/event-stream';
		yourself! !

!Datastar class methodsFor: 'constants' stamp: 'DS 1/1/2026 00:00'!
sseHeadersForHttp11
	^ self sseHeaders
		at: 'Connection' put: 'keep-alive';
		yourself! !

!Datastar class methodsFor: 'instance creation' stamp: 'DS 1/1/2026 00:00'!
streamContents: aBlock
	| out |
	out := WriteStream on: String new.
	aBlock value: (self on: out).
	^ out contents! !

!Datastar class methodsFor: 'constants' stamp: 'DS 1/1/2026 00:00'!
validNamespaces
	^ #(#html #svg #mathml)! !

!Datastar class methodsFor: 'constants' stamp: 'DS 1/1/2026 00:00'!
validPatchModes
	^ #(#outer #inner #replace #prepend #append #before #after #remove)! !

!Datastar methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
append: aKey lines: aString to: dataLines
	"Split on CR, LF, or CRLF in a single pass so no embedded line break can forge SSE fields."

	| line sawCr hasPendingEmpty |
	line := WriteStream on: String new.
	sawCr := false.
	hasPendingEmpty := false.
	aString do: [ :char |
		char = Character lf
			ifTrue: [
				sawCr
					ifTrue: [ sawCr := false ]
					ifFalse: [
						dataLines add: aKey , ' ' , line contents.
						line := WriteStream on: String new.
						hasPendingEmpty := false ] ]
			ifFalse: [
				char = Character cr
					ifTrue: [
						dataLines add: aKey , ' ' , line contents.
						line := WriteStream on: String new.
						sawCr := true.
						hasPendingEmpty := false ]
					ifFalse: [
						sawCr := false.
						hasPendingEmpty := true.
						line nextPut: char ] ] ].
	hasPendingEmpty ifTrue: [
		dataLines add: aKey , ' ' , line contents ]! !

!Datastar methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
appendEscapedAttributeValue: aString on: aStream
	aString do: [ :ch |
		ch = $&
			ifTrue: [ aStream nextPutAll: '&amp;' ]
			ifFalse: [
				ch = $"
					ifTrue: [ aStream nextPutAll: '&quot;' ]
					ifFalse: [
						ch = $<
							ifTrue: [ aStream nextPutAll: '&lt;' ]
							ifFalse: [
								ch = $>
									ifTrue: [ aStream nextPutAll: '&gt;' ]
									ifFalse: [ aStream nextPut: ch ] ] ] ] ]! !

!Datastar methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
appendScriptAttribute: nameObject value: valueObject on: aStream
	| nameString |
	(nameObject notNil and: [ nameObject isString ]) ifFalse: [
		^ self error: 'Datastar script attribute name must be a String' ].
	nameString := nameObject asString.
	nameString isEmpty ifTrue: [
		^ self error: 'Datastar script attribute name cannot be empty' ].
	self validateSingleLine: nameString for: 'script attribute name'.
	nameString do: [ :ch |
		(ch isSeparator or: [ '="<>/''' includes: ch ]) ifTrue: [
			^ self error: 'Invalid character in Datastar script attribute name' ] ].
	(valueObject notNil and: [ valueObject isString ]) ifFalse: [
		^ self error: 'Datastar script attribute value must be a String' ].
	self validateSingleLine: valueObject for: 'script attribute value'.
	aStream space; nextPutAll: nameString; nextPutAll: '="'.
	self appendEscapedAttributeValue: valueObject asString on: aStream.
	aStream nextPut: $"! !

!Datastar methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
appendScriptAttributes: attributesOrNil on: aStream
	| sortedKeys |
	attributesOrNil isNil ifTrue: [ ^ self ].
	attributesOrNil isString ifTrue: [
		^ self error: 'Datastar script attributes must be a collection or dictionary' ].
	(attributesOrNil isKindOf: SequenceableCollection) ifTrue: [
		attributesOrNil do: [ :each |
			(each isKindOf: Association)
				ifTrue: [ self appendScriptAttribute: each key value: each value on: aStream ]
				ifFalse: [
					(each isString and: [ each isEmpty not ]) ifFalse: [
						^ self error: 'Datastar script attribute must be a non-empty String or Association' ].
					self validateSingleLine: each for: 'script attribute'.
					aStream space; nextPutAll: each ] ].
		^ self ].
	sortedKeys := attributesOrNil keys asSortedCollection: [ :left :right |
		left asString <= right asString ].
	sortedKeys do: [ :key |
		self
			appendScriptAttribute: key
			value: (attributesOrNil at: key)
			on: aStream ]! !

!Datastar methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
booleanOption: aValueOrNil default: defaultBoolean named: optionName
	aValueOrNil isNil ifTrue: [ ^ defaultBoolean ].
	(aValueOrNil == true or: [ aValueOrNil == false ]) ifFalse: [
		^ self error: 'Datastar ' , optionName , ' must be a Boolean' ].
	^ aValueOrNil! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
executeScript: jsString
	^ self executeScript: jsString autoRemove: true! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
executeScript: jsString autoRemove: aBoolean
	^ self
		executeScript: jsString
		autoRemove: aBoolean
		attributes: nil
		eventId: nil
		retryDuration: nil! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
executeScript: jsString autoRemove: autoRemoveBool attributes: attributesOrNil eventId: eventIdString retryDuration: retryDurationMs
	| autoRemove tag |
	(jsString notNil and: [ jsString isString ]) ifFalse: [
		^ self error: 'Datastar script must be a String' ].
	autoRemove := self booleanOption: autoRemoveBool default: true named: 'autoRemove'.
	tag := WriteStream on: String new.
	tag nextPutAll: '<script'.
	self appendScriptAttributes: attributesOrNil on: tag.
	autoRemove ifTrue: [ tag nextPutAll: ' data-effect="el.remove()"' ].
	tag nextPut: $>; nextPutAll: jsString; nextPutAll: '</script>'.
	^ self
		patchElements: tag contents
		selector: 'body'
		mode: #append
		useViewTransition: false
		namespace: #html
		eventId: eventIdString
		retryDuration: retryDurationMs! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
executeScript: jsString options: optionsOrNil
	self validateOptions: optionsOrNil allowedKeys: #(#autoRemove #attributes #eventId #retryDuration).
	^ self
		executeScript: jsString
		autoRemove: (self option: #autoRemove from: optionsOrNil)
		attributes: (self option: #attributes from: optionsOrNil)
		eventId: (self option: #eventId from: optionsOrNil)
		retryDuration: (self option: #retryDuration from: optionsOrNil)! !

!Datastar methodsFor: 'initialize-release' stamp: 'DS 1/1/2026 00:00'!
initializeOn: aStream
	stream := aStream.
	^ self! !

!Datastar methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
normalizedOption: aValueOrNil default: defaultSymbol valid: validSymbols named: optionName
	| symbol |
	aValueOrNil isNil ifTrue: [ ^ defaultSymbol ].
	self validateSingleLine: aValueOrNil for: optionName.
	aValueOrNil isEmpty ifTrue: [
		^ self error: 'Invalid Datastar ' , optionName , ': empty string' ].
	symbol := aValueOrNil asSymbol.
	(validSymbols includes: symbol) ifFalse: [
		^ self error: 'Invalid Datastar ' , optionName , ': ' , aValueOrNil asString ].
	^ symbol! !

!Datastar methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
option: aSymbol from: optionsOrNil
	optionsOrNil isNil ifTrue: [ ^ nil ].
	^ optionsOrNil at: aSymbol ifAbsent: [ nil ]! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
patchElements: htmlString
	^ self patchElements: htmlString mode: #outer! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
patchElements: htmlString mode: aMode
	^ self patchElements: htmlString mode: aMode selector: nil! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
patchElements: htmlString mode: aMode selector: selectorString
	^ self patchElements: htmlString mode: aMode selector: selectorString namespace: nil! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
patchElements: htmlString mode: aMode selector: selectorString namespace: aNamespace
	^ self
		patchElements: htmlString
		selector: selectorString
		mode: aMode
		useViewTransition: false
		namespace: aNamespace
		eventId: nil
		retryDuration: nil! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
patchElements: htmlString options: optionsOrNil
	self
		validateOptions: optionsOrNil
		allowedKeys: #(#selector #mode #useViewTransition #viewTransitionSelector #namespace #eventId #retryDuration).
	^ self
		patchElements: htmlString
		selector: (self option: #selector from: optionsOrNil)
		mode: (self option: #mode from: optionsOrNil)
		useViewTransition: (self option: #useViewTransition from: optionsOrNil)
		viewTransitionSelector: (self option: #viewTransitionSelector from: optionsOrNil)
		namespace: (self option: #namespace from: optionsOrNil)
		eventId: (self option: #eventId from: optionsOrNil)
		retryDuration: (self option: #retryDuration from: optionsOrNil)! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
patchElements: htmlString selector: selectorString mode: aMode useViewTransition: useViewTransitionBool namespace: aNamespace eventId: eventIdString retryDuration: retryDurationMs
	^ self
		patchElements: htmlString
		selector: selectorString
		mode: aMode
		useViewTransition: useViewTransitionBool
		viewTransitionSelector: nil
		namespace: aNamespace
		eventId: eventIdString
		retryDuration: retryDurationMs! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
patchElements: htmlString selector: selectorString mode: aMode useViewTransition: useViewTransitionBool viewTransitionSelector: viewTransitionSelectorString namespace: aNamespace eventId: eventIdString retryDuration: retryDurationMs
	| mode namespace useViewTransition dataLines |
	mode := self
		normalizedOption: aMode
		default: self class defaultPatchMode
		valid: self class validPatchModes
		named: 'mode'.
	namespace := self
		normalizedOption: aNamespace
		default: self class defaultNamespace
		valid: self class validNamespaces
		named: 'namespace'.
	useViewTransition := self
		booleanOption: useViewTransitionBool
		default: false
		named: 'useViewTransition'.
	selectorString notNil ifTrue: [
		self validateSingleLine: selectorString for: 'selector' ].
	viewTransitionSelectorString notNil ifTrue: [
		self validateSingleLine: viewTransitionSelectorString for: 'viewTransitionSelector' ].
	htmlString notNil ifTrue: [
		htmlString isString ifFalse: [ ^ self error: 'Datastar elements must be a String' ] ].
	dataLines := OrderedCollection new.
	(selectorString notNil and: [ selectorString isEmpty not ]) ifTrue: [
		dataLines add: 'selector ' , selectorString asString ].
	mode = self class defaultPatchMode ifFalse: [
		dataLines add: 'mode ' , mode asString ].
	useViewTransition ifTrue: [
		dataLines add: 'useViewTransition true'.
		(viewTransitionSelectorString notNil and: [ viewTransitionSelectorString isEmpty not ]) ifTrue: [
			dataLines add: 'viewTransitionSelector ' , viewTransitionSelectorString asString ] ].
	namespace = self class defaultNamespace ifFalse: [
		dataLines add: 'namespace ' , namespace asString ].
	(htmlString notNil and: [ htmlString isEmpty not ]) ifTrue: [
		self append: 'elements' lines: htmlString asString to: dataLines ].
	^ self
		sendEvent: self class patchElementsEventType
		dataLines: dataLines
		eventId: eventIdString
		retryDuration: retryDurationMs! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
patchSignals: jsonString
	^ self patchSignals: jsonString onlyIfMissing: false! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
patchSignals: jsonString onlyIfMissing: aBoolean
	^ self
		patchSignals: jsonString
		onlyIfMissing: aBoolean
		eventId: nil
		retryDuration: nil! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
patchSignals: jsonString onlyIfMissing: onlyIfMissingBool eventId: eventIdString retryDuration: retryDurationMs
	| onlyIfMissing dataLines |
	(jsonString notNil and: [ jsonString isString and: [ jsonString isEmpty not ] ]) ifFalse: [
		^ self error: 'Datastar signals JSON must be a non-empty String' ].
	onlyIfMissing := self
		booleanOption: onlyIfMissingBool
		default: false
		named: 'onlyIfMissing'.
	dataLines := OrderedCollection new.
	onlyIfMissing ifTrue: [ dataLines add: 'onlyIfMissing true' ].
	self append: 'signals' lines: jsonString asString to: dataLines.
	^ self
		sendEvent: self class patchSignalsEventType
		dataLines: dataLines
		eventId: eventIdString
		retryDuration: retryDurationMs! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
patchSignals: jsonString options: optionsOrNil
	self validateOptions: optionsOrNil allowedKeys: #(#onlyIfMissing #eventId #retryDuration).
	^ self
		patchSignals: jsonString
		onlyIfMissing: (self option: #onlyIfMissing from: optionsOrNil)
		eventId: (self option: #eventId from: optionsOrNil)
		retryDuration: (self option: #retryDuration from: optionsOrNil)! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
removeElements: selectorString
	^ self removeElements: selectorString options: nil! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
removeElements: selectorString options: optionsOrNil
	self validateOptions: optionsOrNil allowedKeys: #(#useViewTransition #viewTransitionSelector #eventId #retryDuration).
	(selectorString notNil and: [ selectorString isString and: [ selectorString isEmpty not ] ]) ifFalse: [
		^ self error: 'Datastar removeElements requires a selector' ].
	^ self
		patchElements: nil
		selector: selectorString
		mode: #remove
		useViewTransition: (self option: #useViewTransition from: optionsOrNil)
		viewTransitionSelector: (self option: #viewTransitionSelector from: optionsOrNil)
		namespace: nil
		eventId: (self option: #eventId from: optionsOrNil)
		retryDuration: (self option: #retryDuration from: optionsOrNil)! !

!Datastar methodsFor: 'datastar' stamp: 'DS 1/1/2026 00:00'!
sendEvent: eventType dataLines: dataLines eventId: eventIdString retryDuration: retryDurationMs
	| event |
	(eventType notNil and: [ eventType isString and: [ eventType isEmpty not ] ]) ifFalse: [
		^ self error: 'Datastar eventType must be a non-empty String' ].
	self validateSingleLine: eventType for: 'eventType'.
	eventIdString notNil ifTrue: [
		self validateSingleLine: eventIdString for: 'eventId' ].
	retryDurationMs notNil ifTrue: [
		((retryDurationMs isKindOf: Integer) and: [ retryDurationMs >= 0 ]) ifFalse: [
			^ self error: 'Datastar retryDuration must be a non-negative Integer' ] ].
	event := WriteStream on: String new.
	event nextPutAll: 'event: '; nextPutAll: eventType asString; nextPut: Character lf.
	(eventIdString notNil and: [ eventIdString isEmpty not ]) ifTrue: [
		event nextPutAll: 'id: '; nextPutAll: eventIdString asString; nextPut: Character lf ].
	(retryDurationMs notNil and: [ retryDurationMs ~= self class defaultRetryDuration ]) ifTrue: [
		event nextPutAll: 'retry: '; nextPutAll: retryDurationMs printString; nextPut: Character lf ].
	dataLines do: [ :line |
		self validateSingleLine: line for: 'data'.
		event nextPutAll: 'data: '; nextPutAll: line asString; nextPut: Character lf ].
	event nextPut: Character lf.
	stream nextPutAll: event contents.
	^ self! !

!Datastar methodsFor: 'accessing' stamp: 'DS 1/1/2026 00:00'!
stream
	^ stream! !

!Datastar methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
validateOptions: optionsOrNil allowedKeys: allowedKeys
	optionsOrNil isNil ifTrue: [ ^ self ].
	(optionsOrNil isString or: [ optionsOrNil isKindOf: SequenceableCollection ]) ifTrue: [
		^ self error: 'Datastar options must be a Dictionary' ].
	optionsOrNil keysAndValuesDo: [ :key :value |
		(allowedKeys includes: key) ifFalse: [
			^ self error: 'Unknown Datastar option: ' , key printString ] ].
	^ self! !

!Datastar methodsFor: 'private' stamp: 'DS 1/1/2026 00:00'!
validateSingleLine: aString for: fieldName
	aString isString ifFalse: [
		^ self error: 'Datastar ' , fieldName , ' must be a String' ].
	((aString includes: Character cr) or: [ aString includes: Character lf ]) ifTrue: [
		^ self error: 'Datastar ' , fieldName , ' cannot contain a line break' ].
	^ aString! !
