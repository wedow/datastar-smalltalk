Class {
	#name : 'BaselineOfDatastar',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfDatastar',
	#package : 'BaselineOfDatastar'
}

{ #category : 'baselines' }
BaselineOfDatastar >> baseline: spec [
	<baseline>
	spec for: #common do: [
		spec
			package: 'Datastar';
			package: 'Datastar-Tests' with: [ spec requires: #('Datastar') ].
		spec
			group: 'Core' with: #('Datastar');
			group: 'Tests' with: #('Datastar-Tests');
			group: 'default' with: #('Core' 'Tests') ].
	spec for: #pharo do: [
		spec
			package: 'Datastar-Zinc' with: [ spec requires: #('Datastar') ];
			package: 'Datastar-Zinc-Tests' with: [ spec requires: #('Datastar-Zinc') ].
		spec
			group: 'Zinc' with: #('Datastar-Zinc');
			group: 'Zinc-Tests' with: #('Datastar-Zinc-Tests');
			group: 'all' with: #('Core' 'Tests' 'Zinc' 'Zinc-Tests') ]
]
