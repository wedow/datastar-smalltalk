Smalltalk interchangeVersion: '1.0'!
"Datastar v1 Server-Sent Events (SSE) encoder and signal reader written in pure
ANSI Smalltalk. Transport-agnostic: writes UTF-8-ready text frames onto any
puttable stream and delegates HTTP/UTF-8 encoding and flushing to adapters."!
Class named: 'Datastar' superclass: 'Object' indexedInstanceVariables: #'none'
  instanceVariableNames: 'stream' classVariableNames: 'JsonParser' sharedPools: ''
  classInstanceVariableNames: ''!
Datastar classMethod!
datastarKey
  ^ 'datastar'!
Annotation key: 'category' value: 'constants'!
Datastar classMethod!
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
  ^ self error: 'Invalid UTF-8 sequence in Datastar query'!
Annotation key: 'category' value: 'private'!
Datastar classMethod!
defaultNamespace
  ^ #html!
Annotation key: 'category' value: 'constants'!
Datastar classMethod!
defaultPatchMode
  ^ #outer!
Annotation key: 'category' value: 'constants'!
Datastar classMethod!
defaultRetryDuration
  ^ 1000!
Annotation key: 'category' value: 'constants'!
Datastar classMethod!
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
  ^ bodyString!
Annotation key: 'category' value: 'signals'!
Datastar classMethod!
hexValueOf: aCharacter
  | code |
  code := aCharacter codePoint.
  (code between: 48 and: 57) ifTrue: [ ^ code - 48 ].
  (code between: 65 and: 70) ifTrue: [ ^ code - 55 ].
  (code between: 97 and: 102) ifTrue: [ ^ code - 87 ].
  ^ self error: 'Invalid percent-encoding hex digit'!
Annotation key: 'category' value: 'private'!
Datastar classMethod!
jsonParser
  ^ JsonParser!
Annotation key: 'category' value: 'signals'!
Datastar classMethod!
jsonParser: aBlockOrNil
  JsonParser := aBlockOrNil!
Annotation key: 'category' value: 'signals'!
Datastar classMethod!
nextPercentByteFrom: aReadStream
  | high low |
  aReadStream atEnd ifTrue: [ ^ self error: 'Truncated percent-encoding in Datastar query' ].
  high := self hexValueOf: aReadStream next.
  aReadStream atEnd ifTrue: [ ^ self error: 'Truncated percent-encoding in Datastar query' ].
  low := self hexValueOf: aReadStream next.
  ^ (high bitShift: 4) + low!
Annotation key: 'category' value: 'private'!
Datastar classMethod!
nextUtf8ContinuationByteFrom: aReadStream
  | byte |
  (aReadStream atEnd not and: [ aReadStream next = $% ]) ifFalse: [
  	^ self error: 'Incomplete UTF-8 percent-encoding in Datastar query' ].
  byte := self nextPercentByteFrom: aReadStream.
  (byte bitAnd: 16rC0) = 16r80 ifFalse: [
  	^ self error: 'Invalid UTF-8 continuation byte in Datastar query' ].
  ^ byte!
Annotation key: 'category' value: 'private'!
Datastar classMethod!
on: aStream
  ^ self basicNew initializeOn: aStream!
Annotation key: 'category' value: 'instance creation'!
Datastar classMethod!
patchElementsEventType
  ^ 'datastar-patch-elements'!
Annotation key: 'category' value: 'constants'!
Datastar classMethod!
patchSignalsEventType
  ^ 'datastar-patch-signals'!
Annotation key: 'category' value: 'constants'!
Datastar classMethod!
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
  ^ out contents!
Annotation key: 'category' value: 'private'!
Datastar classMethod!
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
  ^ nil!
Annotation key: 'category' value: 'private'!
Datastar classMethod!
readSignalsForMethod: methodString query: queryStringOrDict body: bodyString
  ^ self
  	readSignalsForMethod: methodString
  	query: queryStringOrDict
  	body: bodyString
  	parser: self jsonParser!
Annotation key: 'category' value: 'signals'!
Datastar classMethod!
readSignalsForMethod: methodString query: queryStringOrDict body: bodyString parser: aParserBlock
  | json |
  aParserBlock isNil ifTrue: [ ^ self error: 'No Datastar JSON parser configured' ].
  json := self extractSignalsJsonForMethod: methodString query: queryStringOrDict body: bodyString.
  ^ self readSignalsFromJson: json parser: aParserBlock!
Annotation key: 'category' value: 'signals'!
Datastar classMethod!
readSignalsFromJson: jsonString parser: aParserBlock
  aParserBlock isNil ifTrue: [ ^ self error: 'No Datastar JSON parser configured' ].
  jsonString isNil ifTrue: [ ^ Dictionary new ].
  jsonString isString ifFalse: [
  	^ self error: 'Datastar signals JSON must be a String' ].
  jsonString isEmpty ifTrue: [ ^ Dictionary new ].
  ^ aParserBlock value: jsonString!
Annotation key: 'category' value: 'signals'!
Datastar classMethod!
sseHeaders
  ^ Dictionary new
  	at: 'Cache-Control' put: 'no-cache';
  	at: 'Content-Type' put: 'text/event-stream';
  	yourself!
Annotation key: 'category' value: 'constants'!
Datastar classMethod!
sseHeadersForHttp11
  ^ self sseHeaders
  	at: 'Connection' put: 'keep-alive';
  	yourself!
Annotation key: 'category' value: 'constants'!
Datastar classMethod!
streamContents: aBlock
  | out |
  out := WriteStream on: String new.
  aBlock value: (self on: out).
  ^ out contents!
Annotation key: 'category' value: 'instance creation'!
Datastar classMethod!
validNamespaces
  ^ #(#html #svg #mathml)!
Annotation key: 'category' value: 'constants'!
Datastar classMethod!
validPatchModes
  ^ #(#outer #inner #replace #prepend #append #before #after #remove)!
Annotation key: 'category' value: 'constants'!
Datastar method!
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
  	dataLines add: aKey , ' ' , line contents ]!
Annotation key: 'category' value: 'private'!
Datastar method!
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
  								ifFalse: [ aStream nextPut: ch ] ] ] ] ]!
Annotation key: 'category' value: 'private'!
Datastar method!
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
  aStream nextPut: $"!
Annotation key: 'category' value: 'private'!
Datastar method!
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
  		on: aStream ]!
Annotation key: 'category' value: 'private'!
Datastar method!
booleanOption: aValueOrNil default: defaultBoolean named: optionName
  aValueOrNil isNil ifTrue: [ ^ defaultBoolean ].
  (aValueOrNil == true or: [ aValueOrNil == false ]) ifFalse: [
  	^ self error: 'Datastar ' , optionName , ' must be a Boolean' ].
  ^ aValueOrNil!
Annotation key: 'category' value: 'private'!
Datastar method!
executeScript: jsString
  ^ self executeScript: jsString autoRemove: true!
Annotation key: 'category' value: 'datastar'!
Datastar method!
executeScript: jsString autoRemove: aBoolean
  ^ self
  	executeScript: jsString
  	autoRemove: aBoolean
  	attributes: nil
  	eventId: nil
  	retryDuration: nil!
Annotation key: 'category' value: 'datastar'!
Datastar method!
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
  	retryDuration: retryDurationMs!
Annotation key: 'category' value: 'datastar'!
Datastar method!
executeScript: jsString options: optionsOrNil
  self validateOptions: optionsOrNil allowedKeys: #(#autoRemove #attributes #eventId #retryDuration).
  ^ self
  	executeScript: jsString
  	autoRemove: (self option: #autoRemove from: optionsOrNil)
  	attributes: (self option: #attributes from: optionsOrNil)
  	eventId: (self option: #eventId from: optionsOrNil)
  	retryDuration: (self option: #retryDuration from: optionsOrNil)!
Annotation key: 'category' value: 'datastar'!
Datastar method!
initializeOn: aStream
  stream := aStream.
  ^ self!
Annotation key: 'category' value: 'initialize-release'!
Datastar method!
normalizedOption: aValueOrNil default: defaultSymbol valid: validSymbols named: optionName
  | symbol |
  aValueOrNil isNil ifTrue: [ ^ defaultSymbol ].
  self validateSingleLine: aValueOrNil for: optionName.
  aValueOrNil isEmpty ifTrue: [
  	^ self error: 'Invalid Datastar ' , optionName , ': empty string' ].
  symbol := aValueOrNil asSymbol.
  (validSymbols includes: symbol) ifFalse: [
  	^ self error: 'Invalid Datastar ' , optionName , ': ' , aValueOrNil asString ].
  ^ symbol!
Annotation key: 'category' value: 'private'!
Datastar method!
option: aSymbol from: optionsOrNil
  optionsOrNil isNil ifTrue: [ ^ nil ].
  ^ optionsOrNil at: aSymbol ifAbsent: [ nil ]!
Annotation key: 'category' value: 'private'!
Datastar method!
patchElements: htmlString
  ^ self patchElements: htmlString mode: #outer!
Annotation key: 'category' value: 'datastar'!
Datastar method!
patchElements: htmlString mode: aMode
  ^ self patchElements: htmlString mode: aMode selector: nil!
Annotation key: 'category' value: 'datastar'!
Datastar method!
patchElements: htmlString mode: aMode selector: selectorString
  ^ self patchElements: htmlString mode: aMode selector: selectorString namespace: nil!
Annotation key: 'category' value: 'datastar'!
Datastar method!
patchElements: htmlString mode: aMode selector: selectorString namespace: aNamespace
  ^ self
  	patchElements: htmlString
  	selector: selectorString
  	mode: aMode
  	useViewTransition: false
  	namespace: aNamespace
  	eventId: nil
  	retryDuration: nil!
Annotation key: 'category' value: 'datastar'!
Datastar method!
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
  	retryDuration: (self option: #retryDuration from: optionsOrNil)!
Annotation key: 'category' value: 'datastar'!
Datastar method!
patchElements: htmlString selector: selectorString mode: aMode useViewTransition: useViewTransitionBool namespace: aNamespace eventId: eventIdString retryDuration: retryDurationMs
  ^ self
  	patchElements: htmlString
  	selector: selectorString
  	mode: aMode
  	useViewTransition: useViewTransitionBool
  	viewTransitionSelector: nil
  	namespace: aNamespace
  	eventId: eventIdString
  	retryDuration: retryDurationMs!
Annotation key: 'category' value: 'datastar'!
Datastar method!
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
  	retryDuration: retryDurationMs!
Annotation key: 'category' value: 'datastar'!
Datastar method!
patchSignals: jsonString
  ^ self patchSignals: jsonString onlyIfMissing: false!
Annotation key: 'category' value: 'datastar'!
Datastar method!
patchSignals: jsonString onlyIfMissing: aBoolean
  ^ self
  	patchSignals: jsonString
  	onlyIfMissing: aBoolean
  	eventId: nil
  	retryDuration: nil!
Annotation key: 'category' value: 'datastar'!
Datastar method!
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
  	retryDuration: retryDurationMs!
Annotation key: 'category' value: 'datastar'!
Datastar method!
patchSignals: jsonString options: optionsOrNil
  self validateOptions: optionsOrNil allowedKeys: #(#onlyIfMissing #eventId #retryDuration).
  ^ self
  	patchSignals: jsonString
  	onlyIfMissing: (self option: #onlyIfMissing from: optionsOrNil)
  	eventId: (self option: #eventId from: optionsOrNil)
  	retryDuration: (self option: #retryDuration from: optionsOrNil)!
Annotation key: 'category' value: 'datastar'!
Datastar method!
removeElements: selectorString
  ^ self removeElements: selectorString options: nil!
Annotation key: 'category' value: 'datastar'!
Datastar method!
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
  	retryDuration: (self option: #retryDuration from: optionsOrNil)!
Annotation key: 'category' value: 'datastar'!
Datastar method!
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
  ^ self!
Annotation key: 'category' value: 'datastar'!
Datastar method!
stream
  ^ stream!
Annotation key: 'category' value: 'accessing'!
Datastar method!
validateOptions: optionsOrNil allowedKeys: allowedKeys
  optionsOrNil isNil ifTrue: [ ^ self ].
  (optionsOrNil isString or: [ optionsOrNil isKindOf: SequenceableCollection ]) ifTrue: [
  	^ self error: 'Datastar options must be a Dictionary' ].
  optionsOrNil keysAndValuesDo: [ :key :value |
  	(allowedKeys includes: key) ifFalse: [
  		^ self error: 'Unknown Datastar option: ' , key printString ] ].
  ^ self!
Annotation key: 'category' value: 'private'!
Datastar method!
validateSingleLine: aString for: fieldName
  aString isString ifFalse: [
  	^ self error: 'Datastar ' , fieldName , ' must be a String' ].
  ((aString includes: Character cr) or: [ aString includes: Character lf ]) ifTrue: [
  	^ self error: 'Datastar ' , fieldName , ' cannot contain a line break' ].
  ^ aString!
Annotation key: 'category' value: 'private'!
