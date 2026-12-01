package funkin.play.event;

/**
 * Psych-side port of the V-Slice SongEvent contract.
 * The public surface follows FunkinCrew/Funkin's SongEvent, but script classes
 * are supplied by Psych's SScript interpreter instead of Polymod macros.
 */
class SongEvent
{
	public var id:String;
	public var processOldEvents:Bool = false;

	public function new(id:String, ?params:Dynamic)
	{
		this.id = id;
		if (params != null && Reflect.hasField(params, 'processOldEvents'))
			this.processOldEvents = Reflect.field(params, 'processOldEvents') == true;
	}

	public function handleEvent(data:Dynamic):Void {}
	public function getEventSchema():Dynamic return null;
		public function getIconPath():String return 'ui/chart-editor/events/default';
		public function getTitle():String return id;

		public function onScriptEvent(?event:Dynamic):Void {}
		public function onCreate(?event:Dynamic):Void {}
		public function onDestroy(?event:Dynamic):Void {}
		public function onUpdate(?event:Dynamic):Void {}
		public function onPause(?event:Dynamic):Void {}
		public function onResume(?event:Dynamic):Void {}
		public function onSongStart(?event:Dynamic):Void {}
		public function onSongEnd(?event:Dynamic):Void {}
		public function onGameOver(?event:Dynamic):Void {}
		public function onNoteIncoming(?event:Dynamic):Void {}
		public function onNoteHit(?event:Dynamic):Void {}
		public function onNoteMiss(?event:Dynamic):Void {}
		public function onNoteHoldDrop(?event:Dynamic):Void {}
		public function onNoteGhostMiss(?event:Dynamic):Void {}
		public function onStepHit(?event:Dynamic):Void {}
		public function onBeatHit(?event:Dynamic):Void {}
		public function onSongEvent(event:Dynamic):Void {}
		public function onCountdownStart(?event:Dynamic):Void {}
		public function onCountdownStep(?event:Dynamic):Void {}
		public function onCountdownEnd(?event:Dynamic):Void {}
		public function onSongLoaded(?event:Dynamic):Void {}
		public function onSongRetry(?event:Dynamic):Void {}
		public function onStateChangeEnd(?event:Dynamic):Void {}
	}
